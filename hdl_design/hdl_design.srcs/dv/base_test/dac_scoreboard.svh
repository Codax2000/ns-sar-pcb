// Compares DAC5311 monitor values with dac_ref_subscriber predictions.
class dac_scoreboard extends uvm_subscriber #(dac5311_packet);

    `uvm_component_utils(dac_scoreboard)

    dac_ref_subscriber predictor;
    int compared;

    function new(string name = "dac_scoreboard", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // t is one decoded DAC5311 frame.
    virtual function void write(dac5311_packet t);
        int expected;
        if (!predictor.prediction(t.channel, t.value, expected))
            return;
        compared++;
        if (t.value != expected)
            `uvm_error(get_type_name(), $sformatf("%s got %0d expected %0d",
                t.channel.name(), t.value, expected))
    endfunction

endclass
