# DV sources. Paths are relative to hdl_design.sim/tb_top/behav/verilator
# (same depth as behav/xsim). From that directory:
#   verilator -f ../../../../hdl_design.srcs/dv/dv_filelist.f
#   xvlog -f ../../../../hdl_design.srcs/dv/dv_filelist.f
# uvm_tb_top.sv is not listed; pass it on the command line.

+incdir+../../../../hdl_design.srcs/dv/agents/bit_bus_agent
+incdir+../../../../hdl_design.srcs/dv/agents/oscillator_agent
+incdir+../../../../hdl_design.srcs/dv/agents/spi_agent
+incdir+../../../../hdl_design.srcs/dv/envs/spi_env
+incdir+../../../../hdl_design.srcs/dv/base_test
+incdir+../../../../hdl_design.srcs/dv/tests
+incdir+../../../../hdl_design.srcs/dv/models
+incdir+../../../../hdl_design.srcs/dv/interfaces

../../../../hdl_design.srcs/dv/agents/bit_bus_agent/bit_bus_if.sv
../../../../hdl_design.srcs/dv/agents/bit_bus_agent/bit_bus_agent_pkg.sv

../../../../hdl_design.srcs/dv/agents/oscillator_agent/oscillator_if.sv
../../../../hdl_design.srcs/dv/agents/oscillator_agent/oscillator_agent_pkg.sv

../../../../hdl_design.srcs/dv/agents/spi_agent/spi_if.sv
../../../../hdl_design.srcs/dv/agents/spi_agent/spi_agent_pkg.sv

../../../../hdl_design.srcs/dv/interfaces/status_if.sv

../../../../hdl_design.srcs/dv/chip_top_regs/chip_regs_dv_pkg.sv
../../../../hdl_design.srcs/dv/models/dac_ref_model_pkg.sv
../../../../hdl_design.srcs/dv/envs/spi_env/spi_env_pkg.sv
../../../../hdl_design.srcs/dv/base_test/base_test_pkg.sv
../../../../hdl_design.srcs/dv/tests/tests_pkg.sv
