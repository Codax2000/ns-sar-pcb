# ---------------------------------------------------------------------------
# Documentation and Register Generation
# ---------------------------------------------------------------------------
# Call `python` and installed CLI tools by name from PATH. That works
# with an activated virtualenv (`make <target>`) and with
# `uv run make <target>` on Linux and Windows.

IMG_SCRIPT   := ./scripts/diagrams.py
HDL_SIM      := scripts/hdl_sim
PYTEST       ?= pytest
SPHINXBUILD  ?= sphinx-build
PEAKRDL      ?= peakrdl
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
.PHONY: uvm.build uvm.sim uvm.regress uvm.wave
.PHONY: vivado.scripts vivado.build vivado.sim vivado.wave

gen: clean
	@mkdir -p $(DAC_RTL_DIR) $(ADC_RTL_DIR) $(dir $(UVM_PKG)) $(DOCS_IMG_DIR)
	$(PEAKRDL) regblock $(UDP_SPEC) $(DAC_SPEC) \
		-o $(DAC_RTL_DIR) \
		--cpuif passthrough \
		--module-name dac_regs_mod \
		--hwif-report \
		--rt-read-response
	$(PEAKRDL) regblock $(UDP_SPEC) $(ADC_SPEC) \
		-o $(ADC_RTL_DIR) \
		--cpuif passthrough \
		--module-name adc_regs_mod \
		--hwif-report \
		--rt-read-response
	$(PEAKRDL) uvm $(UDP_SPEC) $(ADC_SPEC) $(DAC_SPEC) $(TOP_SPEC) \
		-t chip_top \
		-o $(UVM_PKG) \
		--use-factory
	@python $(IMG_SCRIPT)
	@echo "[Makefile] Done."

# Schemdraw figures referenced by the Sphinx sources.
# Written to docs/_static/img/ (gitignored).
diagrams:
	python $(IMG_SCRIPT)

# HTML docs. Pushes to main publish the same build via .github/workflows/docs.yml.
doc: diagrams
	$(SPHINXBUILD) -b html docs docs/_build/html

serve:
	python -m http.server --directory docs/_build/html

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
# Verilator UVM simulation. Working directory is
# hdl_design/hdl_design.sim/tb_top/behav/verilator, the same depth as the
# Vivado GUI directory behav/xsim. Filelist paths are relative to that
# directory. uvm_tb_top.sv is passed on the command line, not in a file list.
# Expect UVM_HOME / UVM_SV / UVM_INC / UVM_DPI from the environment
# (e.g. `module load verilator verilator-uvm`). Example:
#   make uvm.sim UVM_TESTNAME=reg_rw_test
# ---------------------------------------------------------------------------
UVM_TESTNAME ?= base_test
VERILATOR    ?= verilator
HDL          := hdl_design
# From behav/verilator or behav/xsim up to hdl_design/.
SIM_UP       := ../../../../
DV_F         := $(SIM_UP)hdl_design.srcs/dv/dv_filelist.f
DV_INCDIRS_F := $(SIM_UP)hdl_design.srcs/dv/verilator_incdirs.f
RTL_F        := $(SIM_UP)hdl_design.srcs/rtl/rtl_files.f
UVM_TB       := $(SIM_UP)hdl_design.srcs/dv/tb/uvm_tb_top.sv
UVM_BUILD    := $(HDL)/hdl_design.sim/tb_top/behav/verilator

uvm.build:
	mkdir -p $(UVM_BUILD)
	cd $(UVM_BUILD) && $(VERILATOR) --binary --timing --vpi --trace --trace-structs \
		-j 1 -O0 -CFLAGS -O0 -Wno-fatal \
		--x-assign 0 \
		+define+UVM_NO_WAIT_FOR_NBA +define+UVM_POUND_ZERO_COUNT=8 \
		--top-module uvm_tb_top \
		-Mdir . -o uvm_tb \
		+incdir+$(UVM_INC) \
		$(UVM_SV) -f $(DV_INCDIRS_F) -f $(DV_F) -f $(RTL_F) $(UVM_TB) $(UVM_DPI)

uvm.sim: uvm.build
	cd $(UVM_BUILD) && ./uvm_tb +UVM_TESTNAME=$(UVM_TESTNAME) +UVM_NO_RELNOTES

# One build, then every plan testcase for its ``runs`` count.
uvm.regress: uvm.build
	python scripts/uvm_regress.py

# Opens the dump left by the last uvm.sim run (dump.vcd in $(UVM_BUILD)).
uvm.wave:
	$(WAVE) $(UVM_BUILD)/dump.vcd

# ---------------------------------------------------------------------------
# Vivado XSim UVM simulation. Same UVM_TESTNAME plusarg as uvm.sim.
# Working directory is hdl_design/hdl_design.sim/tb_top/behav/xsim (Vivado's
# generated scripts). Example:
#   make vivado.sim UVM_TESTNAME=reg_rw_test
# ---------------------------------------------------------------------------
XSIM_BUILD   := $(HDL)/hdl_design.sim/tb_top/behav/xsim
VIVADO       ?= vivado
XSIM         ?= xsim
SV_SEED      ?= random

vivado.scripts:
	mkdir -p $(XSIM_BUILD)
	printf '%s\n' \
		'if {[catch {' \
		'  open_project $(HDL)/hdl_design.xpr' \
		'  launch_simulation -mode behavioral -scripts_only -simset tb_top' \
		'  close_project' \
		'} err]} { puts stderr $$err; exit 1 }' \
		'exit 0' \
	| $(VIVADO) -mode tcl \
		-log $(XSIM_BUILD)/vivado_export.log \
		-journal $(XSIM_BUILD)/vivado_export.jou

vivado.build: $(XSIM_BUILD)/compile.sh
	cd $(XSIM_BUILD) && ./compile.sh && ./elaborate.sh

$(XSIM_BUILD)/compile.sh: $(HDL)/hdl_design.xpr
	@$(MAKE) vivado.scripts

# Uses Vivado-generated simulate.sh + uvm_tb_top.tcl (log_wave -r / + run all
# when the project has log_all_signals and runtime=all). Sed overrides the
# hardcoded UVM_TESTNAME baked into simulate.sh from the project more_options.
vivado.sim: vivado.build
	sed -i 's/UVM_TESTNAME=[A-Za-z0-9_]*/UVM_TESTNAME=$(UVM_TESTNAME)/g' $(XSIM_BUILD)/simulate.sh
	cd $(XSIM_BUILD) && ./simulate.sh

# Opens the waveform database from the last vivado.sim run.
vivado.wave:
	cd $(XSIM_BUILD) && $(XSIM) --gui uvm_tb_top_behav.wdb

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
