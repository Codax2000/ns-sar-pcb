// Holds writes to registered addresses until the trigger address is written.
class spi_reg_predictor extends uvm_subscriber #(spi_packet);

    `uvm_component_utils(spi_reg_predictor)

    uvm_analysis_port #(spi_packet) ap;

    bit buffered[int];
    spi_packet held[$];
    int trigger_address;
    bit has_trigger;

    function new(string name = "spi_reg_predictor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction : new

    function void add_buffered(int address);
        buffered[address] = 1;
    endfunction

    // address is the SPI word address of the register write that commits.
    function void set_trigger(int address);
        trigger_address = address;
        has_trigger = 1;
    endfunction

    // Send one packet to every listener, including the register predictor.
    virtual function void publish(spi_packet t);
        ap.write(t);
    endfunction

    virtual function void write(spi_packet t);
        bit [14:0] address;
        int i;
        bit commit;

        address = {t.mosi[0][6:0], t.mosi[1]};
        if (!t.mosi[0][7] && buffered.exists(address)) begin
            held.push_back(t);
            return;
        end
        commit = !t.mosi[0][7] && has_trigger && (int'(address) == trigger_address);
        if (commit) begin
            for (i = 0; i < held.size(); i++)
                publish(held[i]);
            held.delete();
        end
        publish(t);
    endfunction : write

endclass : spi_reg_predictor
