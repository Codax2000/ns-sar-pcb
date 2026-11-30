// Observes one DAC5311 serial frame and publishes the integer sample.
class dac5311_monitor extends uvm_monitor;

    `uvm_component_utils(dac5311_monitor)

    virtual dac5311_if vif;
    dac5311_channel_e channel;
    uvm_analysis_port #(dac5311_packet) mon_analysis_port;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        mon_analysis_port = new("mon_analysis_port", this);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        if (!uvm_config_db#(virtual dac5311_if)::get(this, "", "vif", vif))
            `uvm_fatal("DAC5311_MON", "Virtual interface not found")
        if (!uvm_config_db#(dac5311_channel_e)::get(this, "", "channel", channel))
            `uvm_fatal("DAC5311_MON", "Channel not found")
    endfunction

    virtual task run_phase(uvm_phase phase);
        forever begin
            @(negedge vif.syncb);
            collect_frame();
        end
    endtask

    // frame is the 16 bits sampled on falling SCLK, MSB first.
    // Returns the integer sample: data bits [13:6], or -1/-2 for power-down.
    function int decode_frame(bit [15:0] frame);
        if (frame[15:14] == 2'b01)
            return -1;
        if (frame[15:14] == 2'b10)
            return -2;
        return int'(frame[13:6]);
    endfunction

    virtual task collect_frame();
        bit [15:0] frame;
        int bit_count;
        dac5311_packet item;

        frame = '0;
        bit_count = 0;
        while (!vif.syncb) begin
            @(negedge vif.sclk or posedge vif.syncb);
            if (vif.syncb)
                break;
            frame = {frame[14:0], vif.din};
            bit_count++;
        end
        if (bit_count >= 16) begin
            item = dac5311_packet::type_id::create("dac_frame");
            item.channel = channel;
            item.value = decode_frame(frame);
            mon_analysis_port.write(item);
        end
    endtask

endclass
