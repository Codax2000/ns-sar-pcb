/**
Package: base_test_pkg

Contains the base test and associated configuration classes:

- <base_test_cfg>
- <tb_top_cfg>
- <base_test>

*/
`timescale 1ns/1ns

package base_test_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"

    import bit_bus_agent_pkg::*;
    import oscillator_agent_pkg::*;
    import spi_agent_pkg::*;
    import chip_regs_dv_pkg::*;
    import spi_env_pkg::*;
    import dac_ref_model_pkg::dac_ref_model;
    import dac_ref_model_pkg::dac_gen_param_t;
    import dac_ref_model_pkg::dac_channel_e;
    import dac_ref_model_pkg::DACP;
    import dac_ref_model_pkg::DACN;

    `uvm_analysis_imp_decl(_dacp)
    `uvm_analysis_imp_decl(_dacn)
    `uvm_analysis_imp_decl(_reg)

    `include "adc_reg_predictor.svh"
    `include "dac_reg_predictor.svh"
    `include "dac_coverage_collector.svh"
    `include "dac_frame_coverage.svh"
    `include "dac_scoreboard.svh"

    `include "tb_top_cfg.svh"
    `include "base_test_cfg.svh"
    `include "base_test.svh"

endpackage