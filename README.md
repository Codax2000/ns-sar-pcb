# Noise-Shaping SAR PCB

The goal of this project is to create a 2nd-order, noise shaping SAR on a printed circuit board (PCB).

The full documentation can be found on this project's website, on [GitHub Pages](https://codax2000.github.io/ns-sar-pcb/).

## Required Tools

| Tool | Purpose |
| :--- | :--- |
| Git | Version Control |
| UV | Python package manager, used for verification, documentation, high-level simulation |
| Verilator | Digital simulation |
| Xilinx Vivado | Digital logic simulation + synthesis/implementation |
| KiCAD | PCB design and analog simulation w/NgSpice |

## Setup

| Action | Terminal Command | Behavior |
| :--- | :--- | :--- |
| Install Python deps | `uv sync --group dev` | Creates/updates the venv (Python 3.12) with project + pytest. |
| Use the venv | activate `.venv`, or prefix commands with `uv run` | Makefile and scripts call `python` and PATH tools (`peakrdl`, `pytest`, `sphinx-build`). Do not hardcode `.venv/bin/python` or `.venv/Scripts/python`. |
| Check Verilator | `verilator --version` | Needs 5.036+ on `PATH` for cocotb and UVM batch sims. |

## Running a Vivado Simulation in GUI Mode

Open `hdl_design/hdl_design.xpr` in Vivado and click **Run Behavioral Simulation**. The default UVM test runs in the GUI.

## Documentation

Run these from the repository root. Diagram PNGs land in `docs/_static/img/` (gitignored); `make doc` regenerates them before the Sphinx build.

Activate the virtual environment first (`source .venv/bin/activate` on Linux, `.venv\Scripts\activate` on Windows), or prefix with `uv run` (for example `uv run make doc`). Makefile recipes call `python` and PATH tools such as `peakrdl` and `sphinx-build`.

| Action | Terminal Command | Behavior |
| :--- | :--- | :--- |
| Generate register RTL/UVM | `make gen` | PeakRDL register generation and redraw diagrams. |
| Build website | `make doc` | Generate diagrams, then Sphinx HTML into `docs/_build/html`. |
| Preview website | `make serve` | Serve the built HTML locally. |
| Deploy website | `make deploy` | Push `docs/_build/html` to `gh-pages` with `ghp-import`. |

Pushes to `main` that change the docs, Python scripts under `scripts/`, register specifications, or the Python lockfile run [`.github/workflows/docs.yml`](.github/workflows/docs.yml). That workflow regenerates the diagrams, builds the Sphinx site, and publishes to `gh-pages`.

## Python model tests

| Action | Terminal Command | Behavior |
| :--- | :--- | :--- |
| Run all model tests | `make test` or `pytest scripts/models` | Fixed-point, CORDIC, DAC, and SAR model tests. |
| Run one file | `pytest scripts/models/test_sinegen_dac.py` | Only that module. |
| Run one test | `pytest scripts/models/test_sinegen_dac.py::test_name` | Single pytest node. |
| Run a model script | `python -m models.sinegen_dac` | Execute a model from the repo root after `uv sync`. |

To add a model test, drop a `test_*.py` under `scripts/models` (that path is in `pyproject.toml` `testpaths`).

## Cocotb tests (Verilator)

Pytest drives cocotb; each HDL toplevel is built once per session. Coroutines live in `scripts/hdl_sim/tb/` and are listed in `TESTCASES` in `scripts/hdl_sim/test_cocotb.py`.

| Action | Terminal Command | Behavior |
| :--- | :--- | :--- |
| Run all cocotb cases | `pytest scripts/hdl_sim/test_cocotb.py` | Every parametrized case in `TESTCASES`. |
| Run one toplevel | `make spi.sim` | All cases whose id contains `spi` (`-k spi`). Also `chip_top.sim`, `test_dac_top.sim`. |
| Run one case | `pytest scripts/hdl_sim/test_cocotb.py::test_cocotb[test_dac_top.test_frequency_sweep]` | Single parametrized node. |
| Open waves | `make spi.wave` | Opens `scripts/hdl_sim/sim_build/spi/dump.vcd` in gtkwave (`WAVE=…` to override). |
| Sim then waves | `make spi.sim spi.wave` | Run the toplevel, then open its dump. |

To add a cocotb test:

1. Add a `@cocotb.test()` coroutine in `scripts/hdl_sim/tb/<toplevel>.py` (or a new module there for a new HDL toplevel).
2. Append `(hdl_toplevel, test_function_name)` to `TESTCASES` in `scripts/hdl_sim/test_cocotb.py`.
3. If the RTL is new, add its sources to `SOURCES` in that same file.

## UVM tests

Load Verilator and UVM first so `UVM_HOME`, `UVM_SV`, `UVM_INC`, and `UVM_DPI` are set (for example `module load verilator verilator-uvm`).

| Action | Terminal Command | Behavior |
| :--- | :--- | :--- |
| Verilator UVM | `make uvm.sim UVM_TESTNAME=reg_rw_test` | Builds into `hdl_design/hdl_design.sim/tb_top/behav/verilator/` and runs `uvm_tb`. |
| Vivado UVM | `make vivado.sim UVM_TESTNAME=reg_rw_test` | Compiles/elaborates/simulates via Vivado-generated scripts in `…/behav/xsim/`. |
| Regression | `make uvm.regress` | One build, then every plan testcase for its `runs` count (Verilator). |
| Change test | set `UVM_TESTNAME=<name>` | Plusarg passed to either simulator (`base_test` by default). |
| Open Verilator waves | `make uvm.wave` | Opens `hdl_design/hdl_design.sim/tb_top/behav/verilator/dump.vcd` from the last run. |
| Open Vivado waves | `make vivado.wave` | Opens `uvm_tb_top_behav.wdb` from the last `vivado.sim` in the XSim GUI. |
| Sim then waves | `make uvm.sim uvm.wave UVM_TESTNAME=reg_rw_test` | Run Verilator, then open the dump. |

Override `VERILATOR`, `UVM_HOME`, `UVM_SV`, `UVM_INC`, or `UVM_DPI` only when not using the module (or equivalent env). For GUI UVM inside Vivado, use the Vivado section above.

## Cleanup

| Action | Terminal Command | Behavior |
| :--- | :--- | :--- |
| Clean generated artifacts | `make clean` | Removes PeakRDL outputs, cocotb `sim_build`, and the UVM Verilator build dir. |

# AI Tools for this Project

I experimented with Gemini and Aider assistants, but ultimately have been very happy
with the Cursor IDE (Grok Build now I guess).
