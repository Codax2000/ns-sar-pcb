// Covers DAC5311 power-down codes and the 8-bit data field.
class dac_frame_coverage extends uvm_subscriber #(spi_packet);

    `uvm_component_utils(dac_frame_coverage)

    bit [1:0] pd;
    bit [7:0] data;

    covergroup cg;
        option.per_instance = 1;
        cp_pd: coverpoint pd {
            bins pd00 = {2'b00};
            bins pd01 = {2'b01};
            bins pd10 = {2'b10};
        }
        cp_data: coverpoint data iff (pd == 2'b00) {
            bins value[] = {[0:255]};
        }
    endgroup

    function new(string name = "dac_frame_coverage", uvm_component parent = null);
        super.new(name, parent);
        cg = new();
    endfunction

    function void write(spi_packet t);
        bit [15:0] frame;
        if (t.truncated || t.mosi.size() != 2)
            return;
        frame = {t.mosi[0], t.mosi[1]};
        pd = frame[15:14];
        data = frame[13:6];
        cg.sample();
    endfunction

    function void report_phase(uvm_phase phase);
        real pct;
        pct = cg.get_coverage();
        `uvm_info(get_type_name(),
            $sformatf("%s frame coverage %0.2f%%", get_name(), pct), UVM_LOW)
    endfunction

endclass
