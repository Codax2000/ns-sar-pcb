// Passive DAC5311 monitor agent. Compile dac5311_if.sv with this package.
package dac5311_agent_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"

    `include "dac5311_packet.svh"
    `include "dac5311_agent_cfg.svh"
    `include "dac5311_monitor.svh"
    `include "dac5311_agent.svh"

endpackage
