# HDL simulation

Cocotb tests run on Verilator through pytest, so VS Code can launch one test at a time. From the repository root, `uv sync --group dev` installs `cocotb` and `pytest`. Verilator 5.036 or newer must be on `PATH`.

```text
uv run pytest scripts/hdl_sim/test_spi.py::test_write_then_read
uv run pytest scripts/hdl_sim/test_chip_top.py
uv run pytest scripts/hdl_sim/test_test_dac_top.py::test_frequency_sweep
```

`make spi.sim`, `make test_dac_top.sim`, and `make chip_top.sim` from `scripts/hdl_sim` (or `make spi.sim` from the repository root) run the same pytest files. The cocotb coroutines live in `tb/` and are not collected as pytest tests themselves. Each HDL toplevel is built once per pytest session.

`tests/test_spi.py` is now `tb/spi.py` and drives the bare `spi` module. `tb/dac_top.py` exercises `test_dac_top`. `tb/chip_top.py` checks DAC SPI readback and dual power-down frames on `chip_top`.
