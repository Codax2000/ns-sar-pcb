# ---------------------------------------------------------------------------
# Documentation and Register Generation
# ---------------------------------------------------------------------------

IMG_SCRIPT   := ./scripts/diagrams.py
HDL_SIM      := scripts/hdl_sim
PYTEST       ?= uv run pytest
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

.PHONY: gen clean diagrams doc serve deploy uvm.sim uvm.wave vivado.sim

gen: clean
	@mkdir -p $(DAC_RTL_DIR) $(ADC_RTL_DIR) $(dir $(UVM_PKG)) $(DOCS_IMG_DIR)
	peakrdl regblock $(UDP_SPEC) $(DAC_SPEC) \
		-o $(DAC_RTL_DIR) \
		--cpuif passthrough \
		--module-name dac_regs_mod \
		--hwif-report \
		--rt-read-response
	peakrdl regblock $(UDP_SPEC) $(ADC_SPEC) \
		-o $(ADC_RTL_DIR) \
		--cpuif passthrough \
		--module-name adc_regs_mod \
		--hwif-report \
		--rt-read-response
	peakrdl uvm $(UDP_SPEC) $(ADC_SPEC) $(DAC_SPEC) $(TOP_SPEC) \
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
	python -m sphinx.cmd.build -b html docs docs/_build/html

serve:
	python -m http.server --directory docs/_build/html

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
#
# Cloud image defaults (Verilator 5.054 + hopper-patched UVM under /opt):
#   make uvm.sim UVM_TESTNAME=reg_rw_test
#
# Off-cloud / custom UVM: set UVM_HOME (or UVM_SV/UVM_INC/UVM_DPI) and apply
# scripts/uvm_phase_hopper.patch to that UVM tree before the first run.
# ---------------------------------------------------------------------------
UVM_TESTNAME ?= base_test
VERILATOR    ?= /opt/verilator/bin/verilator
UVM_HOME     ?= /opt/uvm-verilator
UVM_SV       ?= $(UVM_HOME)/src/uvm_pkg.sv
UVM_INC      ?= $(UVM_HOME)/src
UVM_DPI      ?= /opt/verilator/uvm/v2020_3_2/dpi/uvm_dpi.cc
HDL          := hdl_design
DV_F         := hdl_design.srcs/dv/dv_filelist.f
RTL_F        := hdl_design.srcs/rtl/rtl_files.f
UVM_BUILD    := $(HDL)/hdl_design.sim

uvm.sim:
	@test -x "$(VERILATOR)" || { echo "VERILATOR not executable: $(VERILATOR)" >&2; exit 1; }
	@test -f "$(UVM_SV)" || { echo "UVM_SV missing: $(UVM_SV) (set UVM_HOME or UVM_SV)" >&2; exit 1; }
	@test -d "$(UVM_INC)" || { echo "UVM_INC missing: $(UVM_INC)" >&2; exit 1; }
	@test -f "$(UVM_DPI)" || { echo "UVM_DPI missing: $(UVM_DPI)" >&2; exit 1; }
	mkdir -p $(UVM_BUILD)
	cd $(HDL) && $(VERILATOR) --binary --timing --vpi --trace --trace-structs \
		-j 1 -O0 -CFLAGS -O0 -Wno-fatal \
		--x-assign 0 \
		+define+UVM_NO_WAIT_FOR_NBA +define+UVM_POUND_ZERO_COUNT=8 \
		--top-module uvm_tb_top \
		-Mdir hdl_design.sim -o uvm_tb \
		+incdir+$(UVM_INC) \
		$(UVM_SV) -f $(DV_F) -f $(RTL_F) $(UVM_DPI)
	cd $(UVM_BUILD) && ./uvm_tb +UVM_TESTNAME=$(UVM_TESTNAME) +UVM_NO_RELNOTES

# Opens the dump left by the last uvm.sim run (dump.vcd in $(UVM_BUILD)).
uvm.wave:
	$(WAVE) $(UVM_BUILD)/dump.vcd

vivado.sim:
	@echo "TODO: run UVM tests in Vivado"

# Local publish of docs/_build/html to the gh-pages branch.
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
	@echo "[Makefile] Done."
