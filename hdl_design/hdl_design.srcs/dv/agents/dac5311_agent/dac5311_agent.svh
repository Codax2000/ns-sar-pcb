// Passive DAC5311 agent. Monitor only; no driver or sequencer.
class dac5311_agent extends uvm_agent;

    `uvm_component_utils(dac5311_agent)

    dac5311_monitor monitor;
    dac5311_agent_cfg cfg;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(dac5311_agent_cfg)::get(this, "", "cfg", cfg))
            `uvm_fatal("DAC5311_AGENT", "Could not attach DAC5311 config")
        is_active = UVM_PASSIVE;
        uvm_config_db#(virtual dac5311_if)::set(this, "monitor", "vif", cfg.vif);
        uvm_config_db#(dac5311_channel_e)::set(this, "monitor", "channel", cfg.channel);
        monitor = dac5311_monitor::type_id::create("monitor", this);
    endfunction

endclass
