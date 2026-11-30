/**
Class: spi_reg_subscriber

Interposer class that deals with prediction. The `write` method should define
how registers react to various register transactions.

By default, passes packets right through to the RAL adapter without any
modification.
*/
class spi_reg_subscriber extends uvm_subscriber #(spi_packet);

    `uvm_component_utils(spi_reg_subscriber)

    uvm_reg_block m_ral;

    // Splitter that holds double-buffered writes. Set by spi_env.
    spi_packet_splitter m_splitter;

    uvm_analysis_port #(spi_packet) reg_analysis_port;
    // Written after the predictor, so listeners see the updated mirror.
    uvm_analysis_port #(spi_packet) committed_ap;

    function new(string name = "spi_reg_subscriber", uvm_component parent = null);
        super.new(name, parent);
        reg_analysis_port = new("reg_analysis_port", this);
        committed_ap = new("committed_ap", this);
    endfunction : new

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        if (!uvm_config_db #(uvm_reg_block)::get(this, "", "m_ral", m_ral))
            `uvm_fatal(get_full_name(), "Could not attach RAL instance");
    endfunction

    // Commits every pending double-buffered write into the RAL mirror and clears is_updated.
    // The SPI word address is shifted to the byte offset used by the register map.
    virtual function void update_double_buffered_register();
        int address;
        spi_buffered_write_s slot;
        uvm_reg rg;

        foreach (m_splitter.buffered_register[address]) begin
            slot = m_splitter.buffered_register[address];
            if (slot.is_updated) begin
                rg = m_ral.default_map.get_reg_by_offset(address << 1);
                void'(rg.predict(slot.data));
                slot.is_updated = 0;
                m_splitter.buffered_register[address] = slot;
            end
        end
    endfunction

    virtual function void write(spi_packet t);
        update_double_buffered_register();
        reg_analysis_port.write(t);
        committed_ap.write(t);
    endfunction : write

endclass : spi_reg_subscriber
