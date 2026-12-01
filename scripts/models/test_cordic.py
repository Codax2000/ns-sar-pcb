"""CORDIC rotator tests."""

import math

import numpy as np
import pytest

from models.cordic import (
    ARCTANGENT_TABLE,
    CORDIC_GAIN,
    FULL_SCALE_CONSTANT,
    ITERATIONS,
    QUADRANT_SHIFT,
    SCALE_MAX,
    _calculate_directions,
    _get_initial_vector,
    _pre_rotate,
    cordic_rotate,
)
from models.fp_array import FixedPointArray


class TestCordic:
    """Tests cosine across all four quadrants."""

    def _angles(self, phase: np.ndarray) -> FixedPointArray:
        """Return phase as signed (16, 16) with the same 16 bits."""
        unsigned = np.asarray(phase, dtype=np.uint16)
        signed = unsigned.astype(np.int16).astype(np.int64)
        return FixedPointArray.from_mantissas(signed, 16, 16)

    def _cosine_tolerance(self, magnitude: int) -> float:
        """Return the absolute cosine tolerance for this starting x."""
        # Half a step of angle error per iteration, plus one step per
        # shifted add, each grown by at most the rotation lengthening.
        angle_lsb = 2.0 * math.pi / (1 << 16)
        angle_error = 0.5 * ITERATIONS * angle_lsb
        shift_error = ITERATIONS * CORDIC_GAIN
        return abs(magnitude) * CORDIC_GAIN * angle_error + shift_error

    def test_arctangent_table_is_a_binary_angle(self) -> None:
        """Tests that table integers round ``atan(2**-i) / (2*pi)``."""
        one_turn = 1 << 16
        for index, entry in enumerate(ARCTANGENT_TABLE):
            turns = math.atan(2.0 ** (-index)) / (2.0 * math.pi)
            expected = math.floor(turns * one_turn + 0.5)
            assert int(entry) == expected
        assert int(ARCTANGENT_TABLE[0]) == 1 << 13
        assert int(ARCTANGENT_TABLE[14]) == 1
        assert int(ARCTANGENT_TABLE[15]) == 0

    def test_initial_magnitude_is_a_sum_of_shifts(self) -> None:
        """Tests the sum of shifted copies of the magnitude constant."""
        scales = np.array([0, 1, 8, 15], dtype=np.int64)
        initial = _get_initial_vector(scales)
        assert int(initial[0]) == 0
        assert int(initial[1]) == FULL_SCALE_CONSTANT >> 4
        assert int(initial[2]) == FULL_SCALE_CONSTANT >> 1
        shifted = (
            (FULL_SCALE_CONSTANT >> 1)
            + (FULL_SCALE_CONSTANT >> 2)
            + (FULL_SCALE_CONSTANT >> 3)
            + (FULL_SCALE_CONSTANT >> 4)
        )
        assert int(initial[3]) == shifted
        assert shifted == 19894
        # Each shift drops bits that one shift of the product would keep.
        assert shifted != (FULL_SCALE_CONSTANT * 15) >> 4

    def test_remaining_angle_keeps_the_low_phase_bits(self) -> None:
        """Tests that the remaining angle keeps the low 14 phase bits."""
        phase = np.array(
            [0, 1, (1 << QUADRANT_SHIFT) - 1, 16384 + 5, 32768 + 7, 65535]
        )
        angles = self._angles(phase)
        scales = np.full(phase.shape, 1, dtype=np.int64)
        magnitude = _get_initial_vector(scales)
        remaining, _x_vector, _y_vector = _pre_rotate(angles, magnitude)
        low_bits = (1 << QUADRANT_SHIFT) - 1
        np.testing.assert_array_equal(
            remaining.get_mantissas(),
            [0, 1, low_bits, 5, 7, low_bits],
        )
        assert remaining.get_quantization() == (16, 16)

    def test_axes_match_quadrant_rotation(self) -> None:
        """Tests the four axes, where the remaining angle is zero."""
        phases = np.array([0, 16384, 32768, 49152], dtype=np.uint16)
        angles = self._angles(phases)
        scales = np.full(phases.shape, 15, dtype=np.uint8)
        cosine = cordic_rotate(scales, angles)
        initial = int(_get_initial_vector(np.array([15]))[0])
        expected = initial * CORDIC_GAIN * np.array([1.0, 0.0, -1.0, 0.0])
        np.testing.assert_allclose(
            cosine.get_mantissas().astype(float),
            expected,
            atol=self._cosine_tolerance(initial),
        )

    def test_output_quantization_is_q1_15(self) -> None:
        """Tests that the cosine uses quantization (16, 15)."""
        phases = np.array(
            [0, 1, 16384, 32768, 49152, 65535], dtype=np.uint16
        )
        cosine = cordic_rotate(15, self._angles(phases))
        assert cosine.get_quantization() == (16, 15)

    def test_all_scales_fit_in_signed_16_bits(self) -> None:
        """Tests that a 16-bit reset leaves x, y, and the angle unchanged."""
        phases = np.arange(1 << 16, dtype=np.uint16)
        scale_count = SCALE_MAX + 1
        phase_grid = np.broadcast_to(phases, (scale_count, phases.size))
        angles = self._angles(np.array(phase_grid, copy=True))
        scales = np.arange(scale_count, dtype=np.int64).reshape(
            scale_count, 1
        )
        magnitude = _get_initial_vector(
            np.broadcast_to(scales, angles.get_mantissas().shape)
        )
        remaining, x_vector, y_vector = _pre_rotate(angles, magnitude)

        def hold(
            vector: FixedPointArray, n: int, r: int
        ) -> FixedPointArray:
            before = vector.get_mantissas()
            low = -(1 << 15)
            high = (1 << 15) - 1
            assert int(np.min(before)) >= low
            assert int(np.max(before)) <= high
            held = vector.re_quantize(n, r)
            np.testing.assert_array_equal(held.get_mantissas(), before)
            assert held.get_quantization() == (n, r)
            return held

        x_vector = hold(x_vector, 16, 15)
        y_vector = hold(y_vector, 16, 15)
        remaining = hold(remaining, 16, 16)
        for index in range(ITERATIONS):
            directions = _calculate_directions(remaining)
            shifted_x = x_vector >> index
            shifted_y = y_vector >> index
            x_vector = hold(x_vector - shifted_y * directions, 16, 15)
            y_vector = hold(y_vector + shifted_x * directions, 16, 15)
            arctangent = FixedPointArray.from_mantissas(
                int(ARCTANGENT_TABLE[index]), 16, 16
            )
            remaining = hold(
                remaining - arctangent * directions, 16, 16
            )

    def test_scale_15_stays_inside_signed_16_bits(self) -> None:
        """Tests that amplitude scale 15 fits in a signed 16-bit word."""
        phases = np.arange(1 << 16, dtype=np.uint16)
        cosine = cordic_rotate(15, self._angles(phases))
        values = cosine.get_mantissas()
        assert int(np.min(values)) >= -(1 << 15)
        assert int(np.max(values)) <= (1 << 15) - 1
        assert int(np.max(np.abs(values))) == 32766

    def test_cosine_at_every_phase(self) -> None:
        """Tests cosine at every phase for amplitude scale 15."""
        phases = np.arange(1 << 16, dtype=np.uint16)
        cosine = cordic_rotate(15, self._angles(phases))
        turns = phases.astype(float) * (2.0 * math.pi / (1 << 16))
        initial = int(_get_initial_vector(np.array([15]))[0])
        ideal = initial * CORDIC_GAIN * np.cos(turns)
        values = np.reshape(cosine.get_mantissas(), -1).astype(float)
        np.testing.assert_allclose(
            values, ideal, atol=self._cosine_tolerance(initial)
        )
        worst = float(np.max(np.abs(values - ideal)))
        assert worst == pytest.approx(12.20, abs=0.05)

    def test_scale_array_broadcasts_to_the_angles(self) -> None:
        """Tests that a length-1 unsigned scale matches a scalar scale."""
        phases = np.array([0, 16384, 32768, 49152], dtype=np.uint16)
        angles = self._angles(phases)
        scalar = cordic_rotate(15, angles)
        array = cordic_rotate(np.array([15], dtype=np.uint8), angles)
        np.testing.assert_array_equal(
            scalar.get_mantissas(), array.get_mantissas()
        )

    def test_rejects_a_magnitude_that_is_not_an_array(self) -> None:
        """Tests that a non-int, non-array magnitude names its type."""
        angles = self._angles(np.array([0]))
        with pytest.raises(TypeError) as caught:
            cordic_rotate([15], angles)
        assert "list" in str(caught.value)
        with pytest.raises(TypeError) as caught:
            cordic_rotate(True, angles)
        assert "bool" in str(caught.value)
        with pytest.raises(TypeError) as caught:
            cordic_rotate(np.uint8(1), angles)
        assert "uint8" in str(caught.value)

    def test_rejects_a_signed_magnitude_array(self) -> None:
        """Tests that a signed magnitude array names its dtype."""
        angles = self._angles(np.array([0]))
        scales = np.array([1], dtype=np.int64)
        with pytest.raises(TypeError) as caught:
            cordic_rotate(scales, angles)
        assert "int64" in str(caught.value)

    def test_rejects_a_magnitude_outside_0_to_15(self) -> None:
        """Tests that an out-of-range scale names the offending value."""
        angles = self._angles(np.array([0, 1]))
        with pytest.raises(ValueError) as caught:
            cordic_rotate(16, angles)
        assert str(caught.value) == (
            "magnitudes must be between 0 and 15, got 16"
        )
        with pytest.raises(ValueError) as caught:
            cordic_rotate(-1, angles)
        assert str(caught.value) == (
            "magnitudes must be between 0 and 15, got -1"
        )
        scales = np.array([0, 20], dtype=np.uint8)
        with pytest.raises(ValueError) as caught:
            cordic_rotate(scales, angles)
        assert str(caught.value) == (
            "magnitudes must be between 0 and 15, got min 0 and max 20"
        )

    def test_rejects_a_magnitude_that_cannot_broadcast(self) -> None:
        """Tests that incompatible shapes are both named."""
        angles = self._angles(np.zeros(4, dtype=np.uint16))
        scales = np.zeros(3, dtype=np.uint8)
        with pytest.raises(ValueError) as caught:
            cordic_rotate(scales, angles)
        message = str(caught.value)
        assert "(3,)" in message
        assert "(4,)" in message

    def test_rejects_a_magnitude_that_changes_the_angle_shape(self) -> None:
        """Tests that a shape-changing broadcast names all three shapes."""
        angles = self._angles(np.zeros(4, dtype=np.uint16))
        scales = np.zeros((4, 1), dtype=np.uint8)
        with pytest.raises(ValueError) as caught:
            cordic_rotate(scales, angles)
        message = str(caught.value)
        assert "(4, 1)" in message
        assert "(4,)" in message
        assert "(4, 4)" in message

    def test_rejects_an_angle_that_is_not_fixed_point(self) -> None:
        """Tests that a non-fixed-point phase names its type."""
        with pytest.raises(TypeError) as caught:
            cordic_rotate(1, np.array([0]))
        assert "ndarray" in str(caught.value)

    def test_rejects_an_angle_with_the_wrong_quantization(self) -> None:
        """Tests that a wrong angle format names the quantization."""
        wider = FixedPointArray.from_mantissas([0], 17, 16)
        with pytest.raises(ValueError) as caught:
            cordic_rotate(1, wider)
        assert "(17, 16)" in str(caught.value)
        shorter = FixedPointArray.from_mantissas([0], 16, 15)
        with pytest.raises(ValueError) as caught:
            cordic_rotate(1, shorter)
        assert "(16, 15)" in str(caught.value)
