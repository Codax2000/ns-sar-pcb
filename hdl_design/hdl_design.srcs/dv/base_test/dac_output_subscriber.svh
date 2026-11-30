// Records DAC5311 integer values from the dacp and dacn monitors.
class dac_output_subscriber extends uvm_subscriber #(dac5311_packet);

    `uvm_component_utils(dac_output_subscriber)

    int dacp_value[$];
    int dacn_value[$];

    function new(string name = "dac_output_subscriber", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // t is one decoded frame. Appends t.value to that channel's record.
    virtual function void write(dac5311_packet t);
        if (t.channel == DACP)
            dacp_value.push_back(t.value);
        else
            dacn_value.push_back(t.value);
        `uvm_info(get_type_name(),
            $sformatf("%s %0d", t.channel.name(), t.value), UVM_MEDIUM)
    endfunction

endclass
