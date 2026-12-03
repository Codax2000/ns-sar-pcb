"""Sine-generator DAC tests."""

import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
import pytest

from models.cordic import cordic_rotate
from models.fp_array import FixedPointArray
from models.sinegen_dac import (
    DEFAULT_OSR,
    calculate_sqnr_db,
    generate_dac_values,
    plot_output,
    plot_spectrum,
)


class TestSineGenDac:
    """Tests DAC generation, input checks, and in-band SQNR."""

    def _assert_rejects(
        self,
        error_type: type[BaseException],
        text: str,
        *args: object,
        **kwargs: object,
    ) -> None:
        """Assert that generate_dac_values raises and names the input."""
        with pytest.raises(error_type) as caught:
            generate_dac_values(*args, **kwargs)
        assert text in str(caught.value)

    def test_phase_follows_the_tuning_word(self) -> None:
        """Tests the 16-bit phase accumulator, including the high bit."""
        slow = generate_dac_values(4, frequency=1, dacp_mode="AC")
        np.testing.assert_array_equal(
            slow["phase"], np.array([0, 1, 2, 3], dtype=np.uint16)
        )
        fast = generate_dac_values(4, frequency=32768, dacp_mode="AC")
        half_turn = 1 << 15
        np.testing.assert_array_equal(
            fast["phase"],
            np.array([0, half_turn, 0, half_turn], dtype=np.uint16),
        )
        angles = FixedPointArray.from_mantissas(
            np.array([-half_turn], dtype=np.int64), 16, 16
        )
        expected = int(cordic_rotate(8, angles).get_mantissas()[0])
        assert int(fast["cosine"].iloc[1]) == expected
        wrapped = generate_dac_values(4, frequency=65535, dacp_mode="AC")
        np.testing.assert_array_equal(
            wrapped["phase"],
            np.array([0, 65535, 65534, 65533], dtype=np.uint16),
        )
        self._assert_rejects(ValueError, "got -1", 4, frequency=-1)
        self._assert_rejects(ValueError, "got 65536", 4, frequency=65536)
        self._assert_rejects(TypeError, "bool", 4, frequency=True)
        self._assert_rejects(TypeError, "float", 4, frequency=1.5)

    def test_defaults_match_div_linear_8_and_div_log_15(self) -> None:
        """Tests the default linear and log dividers, and column order."""
        plain = generate_dac_values(
            8, frequency=1, dacp_mode="AC", dacn_mode="AC"
        )
        explicit = generate_dac_values(
            8,
            frequency=1,
            amplitude_div_linear=8,
            amplitude_div_log=15,
            dsm_enable=False,
            dacp_mode="AC",
            dacn_mode="AC",
            dacp_dc_value=0,
            dacn_dc_value=0,
            vdd=3.3,
        )
        pd.testing.assert_frame_equal(plain, explicit)
        assert list(plain.columns) == [
                "phase",
                "cosine",
                "dacp_value",
                "dacn_value",
                "dacp_voltage",
                "dacn_voltage",
                "error",
            ]

    def test_amplitude_div_log_shifts_the_cosine(self) -> None:
        """Tests a right shift by 15 minus amplitude_div_log."""
        frame = generate_dac_values(
            4,
            frequency=16384,
            amplitude_div_linear=8,
            amplitude_div_log=15,
            dacp_mode="AC",
        )
        signed_phase = frame["phase"].to_numpy().astype(np.int16)
        angles = FixedPointArray.from_mantissas(
            signed_phase.astype(np.int64), 16, 16
        )
        cosine = cordic_rotate(8, angles)
        cos_integers = np.asarray(cosine.get_mantissas(), dtype=np.int64)
        np.testing.assert_array_equal(frame["cosine"], cos_integers)
        assert int(cos_integers.min()) < 0
        shifted = generate_dac_values(
            4,
            frequency=16384,
            amplitude_div_linear=8,
            amplitude_div_log=14,
            dacp_mode="AC",
        )
        np.testing.assert_array_equal(shifted["cosine"], cos_integers >> 1)
        self._assert_rejects(ValueError, "got 16", 4, amplitude_div_linear=16)
        self._assert_rejects(ValueError, "got -1", 4, amplitude_div_log=-1)
        self._assert_rejects(
            TypeError, "uint8", 4, amplitude_div_linear=np.uint8(8)
        )
        self._assert_rejects(TypeError, "float", 4, amplitude_div_log=14.0)

    def test_full_scale_stays_inside_16_bits(self) -> None:
        """Tests that linear 15 and log 15 stay inside 16 bits."""
        frame = generate_dac_values(
            8193,
            frequency=1,
            amplitude_div_linear=15,
            amplitude_div_log=15,
            dacp_mode="AC",
        )
        limit = (1 << 15) - 1
        assert int(frame["cosine"].max()) <= limit
        assert int(frame["cosine"].min()) >= -limit - 1
        angles = FixedPointArray.from_mantissas(
            np.array([8192], dtype=np.int64), 16, 16
        )
        direct = int(cordic_rotate(15, angles).get_mantissas()[0])
        assert int(frame["cosine"].iloc[8192]) == direct

    def test_dc_mode_holds_the_programmed_code(self) -> None:
        """Tests that DC mode replaces one channel and keeps the cosine."""
        frame = generate_dac_values(
            4,
            frequency=1,
            amplitude_div_linear=8,
            amplitude_div_log=15,
            dacp_mode="DC",
            dacn_mode="AC",
            dacp_dc_value=10,
            dacn_dc_value=20,
        )
        np.testing.assert_array_equal(frame["dacp_value"], np.full(4, 10))
        assert (np.any(frame["dacn_value"].to_numpy() != 20))
        both = generate_dac_values(
            4,
            frequency=1,
            dacp_mode="DC",
            dacn_mode="DC",
            dacp_dc_value=3,
            dacn_dc_value=4,
        )
        np.testing.assert_array_equal(both["dacp_value"], np.full(4, 3))
        np.testing.assert_array_equal(both["dacn_value"], np.full(4, 4))
        assert int(np.ptp(both["cosine"])) > 0

    def test_voltages_follow_the_dac_code(self) -> None:
        """Tests that voltage is vdd times the code divided by 256."""
        frame = generate_dac_values(
            4,
            frequency=1,
            dacp_mode="AC",
            dacn_mode="AC",
            vdd=3.3,
        )
        np.testing.assert_allclose(
            frame["dacp_voltage"], frame["dacp_value"] * 3.3 / 256
        )
        np.testing.assert_allclose(
            frame["dacn_voltage"], frame["dacn_value"] * 3.3 / 256
        )

    def test_rejects_a_bad_sample_count(self) -> None:
        """Tests that n_samples names a bad type or value."""
        self._assert_rejects(TypeError, "bool", True)
        self._assert_rejects(TypeError, "float", 4.0)
        self._assert_rejects(ValueError, "got 0", 0)
        self._assert_rejects(ValueError, "got -3", -3)

    def test_rejects_a_bad_dac_mode(self) -> None:
        """Tests that each channel mode names the value it received."""
        self._assert_rejects(TypeError, "dacp", 4, dacp_mode=1)
        self._assert_rejects(ValueError, "got OFF", 4, dacp_mode="OFF")
        self._assert_rejects(TypeError, "dacn", 4, dacn_mode=None)
        self._assert_rejects(ValueError, "got OFF", 4, dacn_mode="OFF")

    def test_rejects_a_bad_dc_value(self) -> None:
        """Tests that each DC code names the value it received."""
        self._assert_rejects(TypeError, "dacp", 4, dacp_dc_value=True)
        self._assert_rejects(ValueError, "got 256", 4, dacp_dc_value=256)
        self._assert_rejects(TypeError, "dacn", 4, dacn_dc_value=1.0)
        self._assert_rejects(ValueError, "got -1", 4, dacn_dc_value=-1)

    def _quantized_sine_frame(self) -> pd.DataFrame:
        """Return a coherent 8-bit sine in the DACP column.

        The tone is bin 64 of 16384 samples. The peak integer is 127,
        so the quantizer does not clip. 128 is midscale.
        """
        n_samples = 2 ** 14
        tone_bin = 64
        amplitude = (1 << 7) - 1
        index = np.arange(n_samples)
        sine = amplitude * np.sin(
            2.0 * np.pi * tone_bin * index / n_samples
        )
        quantized = np.round(sine).astype(np.int64)
        return pd.DataFrame({"dacp_value": quantized + 128})

    def test_full_band_sqnr_matches_quantizer_formula(self) -> None:
        """Tests that an 8-bit coherent sine is near 6.02N + 1.76 dB."""
        frame = self._quantized_sine_frame()
        measured = calculate_sqnr_db(frame, osr=1, warmup_samples=0)
        expected = 6.02 * 8 + 1.76
        assert measured == pytest.approx(expected, abs=1.0)

    def test_default_sqnr_is_the_signal_band(self) -> None:
        """Tests that the default OSR is 32."""
        frame = self._quantized_sine_frame()
        default = calculate_sqnr_db(frame, warmup_samples=0)
        named = calculate_sqnr_db(
            frame, osr=DEFAULT_OSR, warmup_samples=0
        )
        full_band = calculate_sqnr_db(frame, osr=1, warmup_samples=0)
        assert default == pytest.approx(named)
        assert default > full_band

    def test_in_band_sqnr_drops_the_out_of_band_noise(self) -> None:
        """Tests that a narrower band raises the SQNR of white noise."""
        frame = self._quantized_sine_frame()
        full_band = calculate_sqnr_db(frame, osr=1, warmup_samples=0)
        in_band = calculate_sqnr_db(frame, osr=16, warmup_samples=0)
        assert in_band > full_band + 10.0
        assert in_band < full_band + 18.0

    def test_dc_offset_does_not_change_sqnr(self) -> None:
        """Tests that adding DC does not change the in-band SQNR."""
        frame = self._quantized_sine_frame()
        baseline = calculate_sqnr_db(frame, warmup_samples=0)
        shifted = frame.copy()
        shifted["dacp_value"] = shifted["dacp_value"] + 1000
        measured = calculate_sqnr_db(shifted, warmup_samples=0)
        assert measured == pytest.approx(baseline, abs=0.5)

    def test_rejects_a_bad_osr_or_warmup(self) -> None:
        """Tests that OSR and warmup name the value they received."""
        frame = self._quantized_sine_frame()
        with pytest.raises(ValueError) as caught:
            calculate_sqnr_db(frame, osr=0, warmup_samples=0)
        assert "got 0" in str(caught.value)
        with pytest.raises(TypeError) as caught:
            calculate_sqnr_db(frame, osr=True, warmup_samples=0)
        assert "bool" in str(caught.value)
        with pytest.raises(ValueError) as caught:
            calculate_sqnr_db(frame, warmup_samples=len(frame))
        assert str(len(frame)) in str(caught.value)
        with pytest.raises(ValueError) as caught:
            calculate_sqnr_db(frame.iloc[:6], osr=1, warmup_samples=0)
        assert "got osr 1" in str(caught.value)

    def test_plot_functions_return_figures(self) -> None:
        """Tests that the plot helpers draw a short AC waveform."""
        frame = generate_dac_values(
            32, frequency=1, dacp_mode="AC", dacn_mode="AC"
        )
        output = plot_output(frame, 100e6, 16)
        spectrum = plot_spectrum(
            frame, 100e6, osr=2, warmup_samples=0
        )
        assert isinstance(output, plt.Figure)
        assert isinstance(spectrum, plt.Figure)
        plt.close("all")
