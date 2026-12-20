# Verilator `include search paths. Paths are relative to
# hdl_design.sim/tb_top/behav/verilator (same depth as behav/xsim).
# Vivado uses project include dirs instead; do not pass this file to xvlog.
#   verilator -f ../../../../hdl_design.srcs/dv/verilator_incdirs.f \
#             -f ../../../../hdl_design.srcs/dv/dv_filelist.f

+incdir+../../../../hdl_design.srcs/dv/agents/bit_bus_agent
+incdir+../../../../hdl_design.srcs/dv/agents/oscillator_agent
+incdir+../../../../hdl_design.srcs/dv/agents/spi_agent
+incdir+../../../../hdl_design.srcs/dv/envs/spi_env
+incdir+../../../../hdl_design.srcs/dv/base_test
+incdir+../../../../hdl_design.srcs/dv/tests
+incdir+../../../../hdl_design.srcs/dv/models
+incdir+../../../../hdl_design.srcs/dv/interfaces
