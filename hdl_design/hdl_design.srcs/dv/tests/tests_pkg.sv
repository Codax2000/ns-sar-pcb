package tests_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"

    import base_test_pkg::*;

    `include "reg_test_lib.svh"
    `include "dac_freq_change_test.svh"
    `include "dac_mode_switch_test.svh"
    `include "dac_dc_test.svh"
    `include "dac_ac_test.svh"
    `include "dac_dsm_lock_test.svh"

endpackage
