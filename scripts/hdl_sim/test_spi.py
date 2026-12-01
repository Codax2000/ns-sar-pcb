"""Pytest entry for the bare ``spi`` cocotb test."""


def test_write_then_read(cocotb_session) -> None:
    cocotb_session.run("spi", "test_write_then_read")
