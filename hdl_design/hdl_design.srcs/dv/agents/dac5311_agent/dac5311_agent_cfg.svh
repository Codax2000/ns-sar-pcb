// Virtual interface and channel for one passive DAC5311 monitor.
class dac5311_agent_cfg extends uvm_object;

    `uvm_object_utils(dac5311_agent_cfg)

    virtual dac5311_if vif;
    dac5311_channel_e channel;

    function new(string name = "dac5311_agent_cfg");
        super.new(name);
    endfunction

endclass
