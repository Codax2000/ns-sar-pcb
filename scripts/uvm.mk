# Verilator UVM testbench. Not used by Vivado.
#
#   make -f scripts/uvm.mk run TEST=reg_rw_test \
#     UVM_SV=$UVM_HOME/src/uvm_pkg.sv \
#     UVM_INC=$UVM_HOME/src \
#     UVM_DPI=<verilator>/test_regress/t/uvm/v2020_3_2/dpi/uvm_dpi.cc
#
# UVM_HOME is https://github.com/verilator/uvm (IEEE 1800.2-2020.3.1)
# with scripts/uvm_phase_hopper.patch applied. Verilator reuses the
# forked phase and component handles, so stock UVM drops uvm_end below
# zero and never calls task phases. The patch passes those handles
# through a task and a queue. The same patch has a temporary #1us
# poll of the sequencer arbitration wait; wait() on those ints
# never blocks, so time stops while the SPI driver is idle.
# UVM_DPI is Verilator 5.054's matching DPI source
# (test_regress/t/uvm/v2020_3_2/dpi/uvm_dpi.cc).

VERILATOR ?= verilator
TEST      ?= base_test
ROOT      := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/..)
DV        := $(ROOT)/hdl_design/hdl_design.srcs/dv
RTL       := $(ROOT)/hdl_design/hdl_design.srcs/rtl
BUILD     := $(ROOT)/uvm_build

INCDIRS := \
	+incdir+$(UVM_INC) \
	+incdir+$(DV)/agents/bit_bus_agent \
	+incdir+$(DV)/agents/oscillator_agent \
	+incdir+$(DV)/agents/spi_agent \
	+incdir+$(DV)/agents/dac5311_agent \
	+incdir+$(DV)/envs/spi_env \
	+incdir+$(DV)/base_test \
	+incdir+$(DV)/tests \
	+incdir+$(DV)/models \
	+incdir+$(DV)/interfaces

SRCS := \
	$(UVM_SV) \
	$(DV)/agents/bit_bus_agent/bit_bus_if.sv \
	$(DV)/agents/oscillator_agent/oscillator_if.sv \
	$(DV)/agents/spi_agent/spi_if.sv \
	$(DV)/agents/dac5311_agent/dac5311_if.sv \
	$(DV)/interfaces/status_if.sv \
	$(DV)/agents/bit_bus_agent/bit_bus_agent_pkg.sv \
	$(DV)/agents/oscillator_agent/oscillator_agent_pkg.sv \
	$(DV)/agents/spi_agent/spi_agent_pkg.sv \
	$(DV)/chip_top_regs/chip_regs_dv_pkg.sv \
	$(DV)/models/dac_ref_model_pkg.sv \
	$(DV)/agents/dac5311_agent/dac5311_agent_pkg.sv \
	$(DV)/envs/spi_env/spi_env_pkg.sv \
	$(DV)/base_test/base_test_pkg.sv \
	$(DV)/tests/tests_pkg.sv \
	$(RTL)/posedge_detector.sv \
	$(RTL)/registers/sync_nstage.sv \
	$(RTL)/registers/spi.sv \
	$(RTL)/registers/dac/dac_regs_mod_pkg.sv \
	$(RTL)/registers/dac/dac_regs_mod.sv \
	$(RTL)/dac_datapath_submodules/phase_accumulator.sv \
	$(RTL)/dac_datapath_submodules/cordic_glue_logic.sv \
	$(RTL)/dac_datapath_submodules/cordic.sv \
	$(RTL)/dac_datapath_submodules/cordic_rom.sv \
	$(RTL)/dac_datapath_submodules/bypass_mux.sv \
	$(RTL)/dac_datapath_submodules/dsm_error_feedback.sv \
	$(RTL)/dac_datapath_submodules/dac5311_shift_reg.sv \
	$(RTL)/dac_datapath_submodules/dac5311_ctrl.sv \
	$(RTL)/dac_datapath.sv \
	$(RTL)/test_dac_top.sv \
	$(RTL)/chip_top.sv \
	$(DV)/tb/uvm_tb_top.sv

.PHONY: build run

build:
	@test -n "$(UVM_SV)" && test -n "$(UVM_INC)"
	mkdir -p $(BUILD)
	$(VERILATOR) --binary --timing --vpi -j 1 -O0 -CFLAGS -O0 -Wno-fatal \
		--x-assign 0 \
		+define+UVM_NO_WAIT_FOR_NBA +define+UVM_POUND_ZERO_COUNT=8 \
		--top-module uvm_tb_top \
		-Mdir $(BUILD) -o uvm_tb \
		$(INCDIRS) $(SRCS) $(UVM_DPI)

run: build
	$(BUILD)/uvm_tb +UVM_TESTNAME=$(TEST) +UVM_NO_RELNOTES
