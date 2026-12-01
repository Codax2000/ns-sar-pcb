// Compares two DAC SPI monitors with dac_ref_subscriber predictions.
class dac_scoreboard extends uvm_component;

    `uvm_component_utils(dac_scoreboard)

    uvm_analysis_imp_dacp #(spi_packet, dac_scoreboard) dacp_ap;
    uvm_analysis_imp_dacn #(spi_packet, dac_scoreboard) dacn_ap;

    dac_ref_subscriber predictor;
    int compared;

    function new(string name = "dac_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        dacp_ap = new("dacp_ap", this);
        dacn_ap = new("dacn_ap", this);
    endfunction

    function void write_dacp(spi_packet t);
        compare(DACP, t);
    endfunction

    function void write_dacn(spi_packet t);
        compare(DACN, t);
    endfunction

    // t is one SPI frame. Data is MOSI bits [13:6].
    function void compare(dac_channel_e channel, spi_packet t);
        int got;
        int expected;
        bit [15:0] frame;
        if (t.mosi.size() != 2)
            return;
        frame = {t.mosi[0], t.mosi[1]};
        if (frame[15:14] == 2'b01)
            got = -1;
        else if (frame[15:14] == 2'b10)
            got = -2;
        else
            got = int'(frame[13:6]);
        if (!predictor.prediction(channel, got, expected))
            return;
        compared++;
        if (got != expected)
            `uvm_error(get_type_name(), $sformatf("%s got %0d expected %0d",
                channel.name(), got, expected))
    endfunction

endclass
