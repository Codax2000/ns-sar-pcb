// Holds writes to registered addresses, then releases them on the next other write.
class spi_reg_predictor extends uvm_subscriber #(spi_packet);

    `uvm_component_utils(spi_reg_predictor)

    uvm_reg_block m_ral;
    uvm_analysis_port #(spi_packet) ap;

    bit buffered[int];
    spi_packet held[$];

    function new(string name = "spi_reg_predictor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction : new

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(uvm_reg_block)::get(this, "", "m_ral", m_ral))
            `uvm_fatal(get_full_name(), "Could not attach RAL instance");
    endfunction

    function void add_buffered(int address);
        buffered[address] = 1;
    endfunction

    // Send one packet to every listener, including the register predictor.
    virtual function void publish(spi_packet t);
        ap.write(t);
    endfunction

    virtual function void write(spi_packet t);
        bit [14:0] address;
        int i;

        address = {t.mosi[0][6:0], t.mosi[1]};
        if (!t.mosi[0][7] && buffered.exists(address)) begin
            held.push_back(t);
            return;
        end
        // A write to any other address commits the held words, then itself.
        if (!t.mosi[0][7]) begin
            for (i = 0; i < held.size(); i++)
                publish(held[i]);
            held.delete();
        end
        publish(t);
    endfunction : write

endclass : spi_reg_predictor
