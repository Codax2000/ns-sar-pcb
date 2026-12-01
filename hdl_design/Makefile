# Verilator UVM testbench. Apply scripts/uvm_phase_hopper.patch to UVM first.
#
#   make -C hdl_design uvm.sim UVM_TESTNAME=reg_rw_test \
#     UVM_SV=$UVM_HOME/src/uvm_pkg.sv \
#     UVM_INC=$UVM_HOME/src \
#     UVM_DPI=<verilator>/test_regress/t/uvm/v2020_3_2/dpi/uvm_dpi.cc

UVM_TESTNAME ?= base_test
VERILATOR    ?= verilator

HDL   := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
ROOT  := $(abspath $(HDL)/..)
DV    := $(HDL)/hdl_design.srcs/dv
RTL   := $(HDL)/hdl_design.srcs/rtl
BUILD := $(HDL)/uvm_build

INCDIRS := \
	+incdir+$(UVM_INC) \
	+incdir+$(DV)/agents/bit_bus_agent \
	+incdir+$(DV)/agents/oscillator_agent \
	+incdir+$(DV)/agents/spi_agent \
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
	$(DV)/interfaces/status_if.sv \
	$(DV)/agents/bit_bus_agent/bit_bus_agent_pkg.sv \
	$(DV)/agents/oscillator_agent/oscillator_agent_pkg.sv \
	$(DV)/agents/spi_agent/spi_agent_pkg.sv \
	$(DV)/chip_top_regs/chip_regs_dv_pkg.sv \
	$(DV)/models/dac_ref_model_pkg.sv \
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

.PHONY: uvm.sim clean

$(BUILD)/uvm_tb: $(SRCS) $(UVM_DPI)
	@test -n "$(UVM_SV)" && test -n "$(UVM_INC)" && test -n "$(UVM_DPI)"
	mkdir -p $(BUILD)
	$(VERILATOR) --binary --timing --vpi -j 1 -O0 -CFLAGS -O0 -Wno-fatal \
		--x-assign 0 \
		+define+UVM_NO_WAIT_FOR_NBA +define+UVM_POUND_ZERO_COUNT=8 \
		--top-module uvm_tb_top \
		-Mdir $(BUILD) -o uvm_tb \
		$(INCDIRS) $(SRCS) $(UVM_DPI)

uvm.sim: $(BUILD)/uvm_tb
	$(BUILD)/uvm_tb +UVM_TESTNAME=$(UVM_TESTNAME) +UVM_NO_RELNOTES

clean:
	rm -rf $(BUILD)
