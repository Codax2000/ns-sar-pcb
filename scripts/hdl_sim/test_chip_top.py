"""Pytest entry for the ``chip_top`` cocotb test."""


def test_chip_top_dac_connectivity(cocotb_session) -> None:
    cocotb_session.run("chip_top", "test_chip_top_dac_connectivity")
