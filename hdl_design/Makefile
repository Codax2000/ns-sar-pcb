# Verilator UVM testbench. Apply scripts/uvm_phase_hopper.patch to UVM first.
# Output goes in hdl_design.sim, the same directory Vivado uses.
#
#   make -C hdl_design uvm.sim UVM_TESTNAME=reg_rw_test \
#     UVM_SV=$UVM_HOME/src/uvm_pkg.sv \
#     UVM_INC=$UVM_HOME/src \
#     UVM_DPI=<verilator>/test_regress/t/uvm/v2020_3_2/dpi/uvm_dpi.cc

UVM_TESTNAME ?= base_test
VERILATOR    ?= verilator

HDL   := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
DV_F  := $(HDL)/hdl_design.srcs/dv/dv_filelist.f
RTL_F := $(HDL)/hdl_design.srcs/rtl/rtl_files.f
BUILD := $(HDL)/hdl_design.sim

# Source paths in a file list, relative to hdl_design/.
flist_srcs = $(addprefix $(HDL)/,$(shell grep -Ev '^[[:space:]]*(\#|$$|\+)' $(1)))

.PHONY: uvm.sim clean

$(BUILD)/uvm_tb: $(DV_F) $(RTL_F) $(call flist_srcs,$(DV_F)) $(call flist_srcs,$(RTL_F)) $(UVM_SV) $(UVM_DPI)
	@test -n "$(UVM_SV)" && test -n "$(UVM_INC)" && test -n "$(UVM_DPI)"
	mkdir -p $(BUILD)
	$(VERILATOR) --binary --timing --vpi -j 1 -O0 -CFLAGS -O0 -Wno-fatal \
		--x-assign 0 \
		+define+UVM_NO_WAIT_FOR_NBA +define+UVM_POUND_ZERO_COUNT=8 \
		--top-module uvm_tb_top \
		-Mdir $(BUILD) -o uvm_tb \
		+incdir+$(UVM_INC) \
		$(UVM_SV) -f $(DV_F) -f $(RTL_F) $(UVM_DPI)

uvm.sim: $(BUILD)/uvm_tb
	$(BUILD)/uvm_tb +UVM_TESTNAME=$(UVM_TESTNAME) +UVM_NO_RELNOTES

clean:
	rm -rf $(BUILD)
