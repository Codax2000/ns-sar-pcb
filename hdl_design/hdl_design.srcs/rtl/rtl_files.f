# RTL sources. Paths are relative to hdl_design.sim/tb_top/behav/verilator
# (same depth as behav/xsim). From that directory:
#   verilator -f ../../../../hdl_design.srcs/rtl/rtl_files.f
#   xvlog -f ../../../../hdl_design.srcs/rtl/rtl_files.f

../../../../hdl_design.srcs/rtl/posedge_detector.sv
../../../../hdl_design.srcs/rtl/registers/sync_nstage.sv
../../../../hdl_design.srcs/rtl/registers/spi.sv
../../../../hdl_design.srcs/rtl/registers/dac/dac_regs_mod_pkg.sv
../../../../hdl_design.srcs/rtl/registers/dac/dac_regs_mod.sv
../../../../hdl_design.srcs/rtl/registers/adc/adc_regs_mod_pkg.sv
../../../../hdl_design.srcs/rtl/registers/adc/adc_regs_mod.sv
../../../../hdl_design.srcs/rtl/data_mem/adc_output_mem.sv
../../../../hdl_design.srcs/rtl/adc_top.sv
../../../../hdl_design.srcs/rtl/dac_datapath_submodules/phase_accumulator.sv
../../../../hdl_design.srcs/rtl/dac_datapath_submodules/cordic_glue_logic.sv
../../../../hdl_design.srcs/rtl/dac_datapath_submodules/cordic.sv
../../../../hdl_design.srcs/rtl/dac_datapath_submodules/cordic_rom.sv
../../../../hdl_design.srcs/rtl/dac_datapath_submodules/bypass_mux.sv
../../../../hdl_design.srcs/rtl/dac_datapath_submodules/dsm_error_feedback.sv
../../../../hdl_design.srcs/rtl/dac_datapath_submodules/dac5311_shift_reg.sv
../../../../hdl_design.srcs/rtl/dac_datapath_submodules/dac5311_ctrl.sv
../../../../hdl_design.srcs/rtl/dac_datapath.sv
../../../../hdl_design.srcs/rtl/test_dac_top.sv
../../../../hdl_design.srcs/rtl/chip_top.sv
