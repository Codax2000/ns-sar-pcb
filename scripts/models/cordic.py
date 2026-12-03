"""Rotation-mode CORDIC that returns a scaled sine.
"""

from __future__ import annotations

import math

import numpy as np

from models.fp_array import FixedPointArray

ITERATIONS = 16
QUADRANT_SHIFT = 14
SCALE_MAX = 15
# Starting x for scale 15 is about full scale after the rotations.
FULL_SCALE_CONSTANT = 21223


def calculate_arctangent_table() -> np.ndarray:
    """Return ``atan(2**(-i)) / (2*pi)`` rounded half up, per step."""
    table = np.empty(ITERATIONS, dtype=np.int64)
    for index in range(ITERATIONS):
        turns = math.atan(2.0 ** (-index)) / (2.0 * math.pi)
        table[index] = math.floor(turns * (1 << 16) + 0.5)
    return table


def calculate_cordic_gain() -> float:
    """Return the product of ``sqrt(1 + 2**(-2*i))`` over each step."""
    gain = 1.0
    for index in range(ITERATIONS):
        gain *= math.sqrt(1.0 + 2.0 ** (-2 * index))
    return gain


ARCTANGENT_TABLE = calculate_arctangent_table()
CORDIC_GAIN = calculate_cordic_gain()


def _check_magnitude_types(magnitudes: int | np.ndarray) -> None:
    """Raise TypeError unless magnitudes is an int or unsigned array."""
    if isinstance(magnitudes, bool) or not (
        isinstance(magnitudes, int) or isinstance(magnitudes, np.ndarray)
    ):
        received = type(magnitudes).__name__
        raise TypeError(
            "magnitudes must be an int or a numpy array, "
            f"got {received}"
        )
    if isinstance(magnitudes, np.ndarray) and not np.issubdtype(
        magnitudes.dtype, np.unsignedinteger
    ):
        raise TypeError(
            "magnitudes must have an unsigned integer dtype, "
            f"got {magnitudes.dtype}"
        )


def _check_magnitude_range(magnitudes: int | np.ndarray) -> None:
    """Raise ValueError when a magnitude is outside 0 to 15."""
    if isinstance(magnitudes, np.ndarray):
        if magnitudes.size:
            found_min = int(np.min(magnitudes))
            found_max = int(np.max(magnitudes))
            if found_min < 0 or found_max > SCALE_MAX:
                raise ValueError(
                    "magnitudes must be between 0 and 15, "
                    f"got min {found_min} and max {found_max}"
                )
    elif magnitudes < 0 or magnitudes > SCALE_MAX:
        raise ValueError(
            f"magnitudes must be between 0 and 15, got {magnitudes}"
        )


def _check_angle_types(angles: FixedPointArray) -> None:
    """Raise TypeError unless angles is a FixedPointArray."""
    if not isinstance(angles, FixedPointArray):
        raise TypeError(
            "angles must be a FixedPointArray, "
            f"got {type(angles).__name__}"
        )


def _check_angle_quantization(angles: FixedPointArray) -> None:
    """Raise ValueError unless angles use quantization (16, 16)."""
    quantization = angles.get_quantization()
    if quantization != (16, 16):
        raise ValueError(
            "angles quantization must be (16, 16), "
            f"got {quantization}"
        )


def _check_shapes(
    magnitudes: int | np.ndarray, angles: FixedPointArray
) -> None:
    """Raise ValueError unless magnitudes broadcast onto the angles."""
    angle_shape = angles.get_mantissas().shape
    magnitude_shape = np.shape(magnitudes)
    try:
        broadcast_shape = np.broadcast_shapes(
            magnitude_shape, angle_shape
        )
    except ValueError as error:
        raise ValueError(
            f"magnitudes shape {magnitude_shape} cannot broadcast "
            f"to angles shape {angle_shape}"
        ) from error
    if broadcast_shape != angle_shape:
        raise ValueError(
            f"magnitudes shape {magnitude_shape} broadcasts to "
            f"{broadcast_shape}, which changes angles shape "
            f"{angle_shape}"
        )


def cordic_rotate(
    magnitudes: int | np.ndarray, angles: FixedPointArray
) -> FixedPointArray:
    """Return ``magnitudes / 15 * sin(angles)`` as a FixedPointArray.

    Parameters
    ----------
    magnitudes : int or numpy.ndarray
        Scaling factor from 0 to 15. An int, or an unsigned-integer
        array that broadcasts to ``angles`` without changing its shape.
    angles : FixedPointArray
        Angle in turns, quantization ``(16, 16)``.

    Returns
    -------
    FixedPointArray
        Sine in signed Q1.15, quantization ``(16, 15)``. The HDL
        rotator drives the DAC from this same ``y`` output.

    Raises
    ------
    TypeError
        If ``magnitudes`` or ``angles`` has the wrong type.
    ValueError
        If a scale, shape, or angle quantization is wrong.
    """
    _check_magnitude_types(magnitudes)
    _check_magnitude_range(magnitudes)
    _check_angle_types(angles)
    _check_angle_quantization(angles)
    _check_shapes(magnitudes, angles)

    angle_shape = angles.get_mantissas().shape
    scales = np.broadcast_to(
        np.asarray(magnitudes, dtype=np.int64), angle_shape
    )
    magnitude = _get_initial_vector(scales)
    remaining_angles, x_vector, y_vector = _pre_rotate(angles, magnitude)
    for index in range(ITERATIONS):
        directions = _calculate_directions(remaining_angles)
        shifted_x = x_vector >> index
        shifted_y = y_vector >> index
        x_vector = (x_vector - shifted_y * directions).re_quantize(
            16, 15
        )
        y_vector = (y_vector + shifted_x * directions).re_quantize(
            16, 15
        )
        # +1 when the remaining angle is >= 0, so the arctangent
        # is subtracted.
        arctangent = FixedPointArray.from_mantissas(
            int(ARCTANGENT_TABLE[index]), 16, 16
        )
        remaining_angles = (
            remaining_angles - arctangent * directions
        ).re_quantize(16, 16)
    return y_vector


def _get_initial_vector(scales: np.ndarray) -> np.ndarray:
    """Return the starting x integer for each scale."""
    total = np.zeros(scales.shape, dtype=np.int64)
    for bit in range(4):
        # Bit 0 is the least significant bit. Shift toward -infinity.
        shifted = FULL_SCALE_CONSTANT >> (4 - bit)
        total = total + ((scales >> bit) & 1) * shifted
    return total


def _pre_rotate(
    angles: FixedPointArray, magnitude: np.ndarray
) -> tuple[FixedPointArray, FixedPointArray, FixedPointArray]:
    """Return the remaining angle and put the magnitude on one axis.

    Quadrant 0 is +x, 1 is +y, 2 is -x, and 3 is -y.
    """
    phase = np.asarray(angles.get_mantissas(), dtype=np.int64)
    # Quadrant is the top two bits of the 16-bit pattern.
    pattern = phase & 0xFFFF
    quadrant = pattern >> QUADRANT_SHIFT
    offset = pattern & ((1 << QUADRANT_SHIFT) - 1)
    remaining_angles = FixedPointArray.from_mantissas(offset, 16, 16)
    zeros = np.zeros(magnitude.shape, dtype=np.int64)
    on_axis = [
        quadrant == 0,
        quadrant == 1,
        quadrant == 2,
        quadrant == 3,
    ]
    rotated_x = np.select(
        on_axis, [magnitude, zeros, -magnitude, zeros]
    )
    rotated_y = np.select(
        on_axis, [zeros, magnitude, zeros, -magnitude]
    )
    return (
        remaining_angles,
        FixedPointArray.from_mantissas(rotated_x, 16, 15),
        FixedPointArray.from_mantissas(rotated_y, 16, 15),
    )


def _calculate_directions(remaining_angles: FixedPointArray) -> np.ndarray:
    """Return +1 when the remaining angle is >= 0, otherwise -1."""
    return np.where(remaining_angles < 0, -1, 1)


def main() -> None:
    """Plot sine for scale 15 against the ideal value."""
    import matplotlib.pyplot as plt

    # simulation testcase: phase = 0x0710, scale = 8
    phase = FixedPointArray.from_mantissas(0x0710, 16, 16)
    scale = 8
    sine = cordic_rotate(scale, phase)

    phases = np.arange(1 << 16, dtype=np.uint16)
    signed = phases.astype(np.int16).astype(np.int64)
    angles = FixedPointArray.from_mantissas(signed, 16, 16)
    sine = cordic_rotate(15, angles)
    turns = phases.astype(float) * (2.0 * math.pi / (1 << 16))
    output = np.reshape(sine.to_float(), -1)
    initial = int(_get_initial_vector(np.array([15]))[0])
    ideal = (initial / (1 << 15)) * CORDIC_GAIN * np.sin(turns)
    figure, axis = plt.subplots(figsize=(8, 4))
    axis.plot(turns, output, label="CORDIC sine")
    axis.plot(turns, ideal, linestyle="--", label="Ideal")
    axis.set_xlabel("Phase (radians; input is a fraction of a turn)")
    axis.set_ylabel("Sine")
    axis.legend()
    figure.tight_layout()
    figure.savefig("cordic.png")


if __name__ == "__main__":
    main()
