# ---------------------------------------------------------------------------
# Documentation and Register Generation
# ---------------------------------------------------------------------------
# Invoke Python as `$(PYTHON)` (default: `python` from PATH) and package
# CLIs as `$(PYTHON) -m <module>`. That works with an activated venv and
# with `uv run make <target>` on Linux and Windows, and it survives
# relocated virtualenvs whose console-script shebangs are stale.

PYTHON       ?= python
IMG_SCRIPT   := ./scripts/diagrams.py
HDL_SIM      := scripts/hdl_sim
PYTEST       ?= $(PYTHON) -m pytest
WAVE         ?= gtkwave

# RDL Source Specs
UDP_SPEC     := ./hdl_design/hdl_design.srcs/registers/regblock_udps.rdl
DAC_SPEC     := ./hdl_design/hdl_design.srcs/registers/dac_registers.rdl
ADC_SPEC     := ./hdl_design/hdl_design.srcs/registers/adc_registers.rdl
TOP_SPEC     := ./hdl_design/hdl_design.srcs/registers/chip_top.rdl

# Output Paths
DAC_RTL_DIR  := ./hdl_design/hdl_design.srcs/rtl/registers/dac
ADC_RTL_DIR  := ./hdl_design/hdl_design.srcs/rtl/registers/adc
TOP_HTML_DIR := ./docs/docs/chip_top
DOCS_IMG_DIR := ./docs/docs/img
UVM_PKG      := ./hdl_design/hdl_design.srcs/dv/chip_top_regs/chip_regs_dv_pkg.sv
ADC_SYNC     := ./hdl_design/hdl_design.srcs/rtl/registers/adc/adc_reg_sync.sv
C_HEADER     := ./software/firmware/src/registers/chip_top_registers.h

.PHONY: gen clean diagrams doc serve test deploy
.PHONY: uvm.build uvm.sim uvm.regress uvm.wave vivado.sim

gen: clean
	@mkdir -p $(DAC_RTL_DIR) $(ADC_RTL_DIR) $(dir $(UVM_PKG)) $(DOCS_IMG_DIR)
	$(PYTHON) -m peakrdl regblock $(UDP_SPEC) $(DAC_SPEC) \
		-o $(DAC_RTL_DIR) \
		--cpuif passthrough \
		--module-name dac_regs_mod \
		--hwif-report \
		--rt-read-response
	$(PYTHON) -m peakrdl regblock $(UDP_SPEC) $(ADC_SPEC) \
		-o $(ADC_RTL_DIR) \
		--cpuif passthrough \
		--module-name adc_regs_mod \
		--hwif-report \
		--rt-read-response
	$(PYTHON) -m peakrdl uvm $(UDP_SPEC) $(ADC_SPEC) $(DAC_SPEC) $(TOP_SPEC) \
		-t chip_top \
		-o $(UVM_PKG) \
		--use-factory
	@$(PYTHON) $(IMG_SCRIPT)
	@echo "[Makefile] Done."

# Schemdraw figures referenced by the Sphinx sources.
# Written to docs/_static/img/ (gitignored).
diagrams:
	$(PYTHON) $(IMG_SCRIPT)

# HTML docs. Pushes to main publish the same build via .github/workflows/docs.yml.
doc: diagrams
	$(PYTHON) -m sphinx.cmd.build -b html docs docs/_build/html

serve:
	$(PYTHON) -m http.server --directory docs/_build/html

# Model unit tests (no HDL simulator required).
test:
	$(PYTEST) scripts/models

# ---------------------------------------------------------------------------
# Cocotb + Verilator block-level tests via pytest. Examples:
#   make spi.sim          -> run the test in scripts/hdl_sim/tb/spi.py
#   make test_dac_top.sim
#   make chip_top.sim
#   make spi.sim spi.wave -> run, then open dump.vcd in gtkwave
# ---------------------------------------------------------------------------
%.sim:
	$(PYTEST) $(HDL_SIM)/test_cocotb.py -k "$*"

%.wave:
	$(WAVE) $(HDL_SIM)/sim_build/$*/dump.vcd

# ---------------------------------------------------------------------------
# Verilator UVM simulation. Filelist paths are relative to hdl_design/.
# Expect UVM_HOME / UVM_SV / UVM_INC / UVM_DPI from the environment
# (e.g. `module load verilator verilator-uvm`). Example:
#   make uvm.sim UVM_TESTNAME=reg_rw_test
# ---------------------------------------------------------------------------
UVM_TESTNAME        ?= base_test
VERILATOR           ?= verilator
HDL                 := hdl_design
DV_F                := hdl_design.srcs/dv/dv_filelist.f
RTL_F               := hdl_design.srcs/rtl/rtl_files.f
VERILATOR_SIM_BUILD := hdl_design.sim/verilator_build
UVM_BUILD           := $(HDL)/$(VERILATOR_SIM_BUILD)

uvm.build:
	mkdir -p $(UVM_BUILD)
	cd $(HDL) && $(VERILATOR) --binary --timing --vpi --trace --trace-structs \
		-j 1 -O0 -CFLAGS -O0 -Wno-fatal \
		--x-assign 0 \
		+define+UVM_NO_WAIT_FOR_NBA +define+UVM_POUND_ZERO_COUNT=8 \
		--top-module uvm_tb_top \
		-Mdir $(VERILATOR_SIM_BUILD) -o uvm_tb \
		+incdir+$(UVM_INC) \
		$(UVM_SV) -f $(DV_F) -f $(RTL_F) $(UVM_DPI)

uvm.sim: uvm.build
	cd $(UVM_BUILD) && ./uvm_tb +UVM_TESTNAME=$(UVM_TESTNAME) +UVM_NO_RELNOTES

# One build, then every plan testcase for its ``runs`` count.
uvm.regress: uvm.build
	$(PYTHON) scripts/uvm_regress.py

# Opens the dump left by the last uvm.sim run (dump.vcd in $(UVM_BUILD)).
uvm.wave:
	$(WAVE) $(UVM_BUILD)/dump.vcd

vivado.sim:
	@echo "TODO: run UVM tests in Vivado"

# Local publish of docs/_build/html to the gh-pages branch.
# ghp-import is not a project dependency; install it separately if needed.
deploy:
	@ghp-import -m "Update documentation" -b gh-pages docs/_build/html --push --no-jekyll
	@echo "[Makefile] Deployed to GitHub Pages. New site should be visible in a few minutes."

clean:
	@echo "[Makefile] Cleaning generated files..."
	@rm -rf $(DAC_RTL_DIR)
	@rm -rf $(ADC_RTL_DIR)
	@rm -rf $(TOP_HTML_DIR)
	@rm -f $(UVM_PKG)
	@rm -f $(ADC_SYNC)
	@rm -f $(C_HEADER)
	@rm -rf $(DOCS_IMG_DIR)
	@rm -rf ./docs/site
	@rm -rf ./scripts/img
	@rm -rf ./scripts/__pycache__
	@rm -rf ./scripts/models/__pycache__
	@rm -rf $(HDL_SIM)/sim_build $(HDL_SIM)/results.xml $(HDL_SIM)/verilator.log
	@rm -rf $(UVM_BUILD)
	@rm -rf .aider*
	@rm -rf ./hdl_design/hdl_design.sim
	@echo "[Makefile] Done."
