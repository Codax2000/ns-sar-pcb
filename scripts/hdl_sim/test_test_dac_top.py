"""Pytest entries for the ``test_dac_top`` cocotb tests."""


def test_frequency_write_read(cocotb_session) -> None:
    cocotb_session.run("test_dac_top", "test_frequency_write_read")


def test_frequency_sweep(cocotb_session) -> None:
    cocotb_session.run("test_dac_top", "test_frequency_sweep")


def test_amplitude_sweep(cocotb_session) -> None:
    cocotb_session.run("test_dac_top", "test_amplitude_sweep")


def test_ac_dc_mode(cocotb_session) -> None:
    cocotb_session.run("test_dac_top", "test_ac_dc_mode")
