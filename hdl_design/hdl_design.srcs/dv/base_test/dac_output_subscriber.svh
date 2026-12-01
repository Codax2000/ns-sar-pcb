// Records integer samples from the DACP and DACN SPI monitors.
class dac_output_subscriber extends uvm_component;

    `uvm_component_utils(dac_output_subscriber)

    uvm_analysis_imp_dacp #(spi_packet, dac_output_subscriber) dacp_ap;
    uvm_analysis_imp_dacn #(spi_packet, dac_output_subscriber) dacn_ap;

    int dacp_value[$];
    int dacn_value[$];

    function new(string name = "dac_output_subscriber", uvm_component parent = null);
        super.new(name, parent);
        dacp_ap = new("dacp_ap", this);
        dacn_ap = new("dacn_ap", this);
    endfunction

    function void write_dacp(spi_packet t);
        record(DACP, t);
    endfunction

    function void write_dacn(spi_packet t);
        record(DACN, t);
    endfunction

    // t is one SPI frame. Data is MOSI bits [13:6].
    function void record(dac_channel_e channel, spi_packet t);
        int value;
        bit [15:0] frame;
        if (t.mosi.size() != 2)
            return;
        frame = {t.mosi[0], t.mosi[1]};
        if (frame[15:14] == 2'b01)
            value = -1;
        else if (frame[15:14] == 2'b10)
            value = -2;
        else
            value = int'(frame[13:6]);
        if (channel == DACP)
            dacp_value.push_back(value);
        else
            dacn_value.push_back(value);
        `uvm_info(get_type_name(),
            $sformatf("%s %0d", channel.name(), value), UVM_MEDIUM)
    endfunction

endclass
