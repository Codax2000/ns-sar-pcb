// Splits one SPI burst into one packet per register word.
class spi_packet_splitter extends uvm_subscriber #(spi_packet);

    `uvm_component_utils(spi_packet_splitter)

    uvm_analysis_port #(spi_packet) ap;

    function new(string name = "spi_packet_splitter",
                 uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction : new

    virtual function void write(spi_packet t);
        spi_packet current;
        bit [7:0] mosi0, mosi1;
        bit [7:0] miso0, miso1;
        int address;
        bit rd_en;
        spi_packet t_clone;

        if (t.mosi.size() < 4 || t.miso.size() < 4) begin
            `uvm_error("spi_packet_splitter", $sformatf(
                "SPI packet has %0d MOSI bytes and %0d MISO bytes; at least 4 of each are required",
                t.mosi.size(), t.miso.size()))
            return;
        end

        if (!$cast(t_clone, t.clone()))
            `uvm_fatal("spi_packet_splitter", "Failed to cast cloned packet")

        mosi0 = t_clone.mosi.pop_front();
        mosi1 = t_clone.mosi.pop_front();
        miso0 = t_clone.miso.pop_front();
        miso1 = t_clone.miso.pop_front();

        rd_en = mosi0[7];
        address[14:0] = {mosi0[6:0], mosi1};

        while (t_clone.mosi.size() >= 2 && t_clone.miso.size() >= 2) begin
            current = spi_packet::type_id::create("current_pkt");
            current.mosi.push_back({rd_en, address[14:8]});
            current.mosi.push_back(address[7:0]);
            current.miso.push_back(miso0);
            current.miso.push_back(miso1);
            current.mosi.push_back(t_clone.mosi.pop_front());
            current.mosi.push_back(t_clone.mosi.pop_front());
            current.miso.push_back(t_clone.miso.pop_front());
            current.miso.push_back(t_clone.miso.pop_front());
            ap.write(current);
            address++;
        end
    endfunction : write

endclass : spi_packet_splitter
