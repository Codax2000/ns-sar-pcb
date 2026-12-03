// Covers the DAC settings in effect for a settled frame.
class dac_coverage_collector extends uvm_component;

    `uvm_component_utils(dac_coverage_collector)

    bit en[2];
    bit ac[2];
    bit [15:0] frequency;
    bit [7:0] clk_div;
    bit [7:0] dc_hold[2];
    bit [1:0] kind;
    bit [7:0] dc_value;

    covergroup cg;
        option.per_instance = 1;
        cp_mode: coverpoint kind {
            bins off = {2'd0};
            bins dc  = {2'd1};
            bins ac  = {2'd2};
        }
        cp_freq: coverpoint frequency {
            bins zero = {16'h0000};
            bins low  = {[16'h0001:16'h0fff]};
            bins mid  = {[16'h1000:16'h7fff]};
            bins high = {[16'h8000:16'hffff]};
        }
        cp_div: coverpoint clk_div {
            bins none = {8'h00};
            bins low  = {[8'h01:8'h0f]};
            bins high = {[8'h10:8'hff]};
        }
        cp_dc: coverpoint dc_value {
            bins zero = {8'h00};
            bins low  = {[8'h01:8'h7f]};
            bins high = {[8'h80:8'hfe]};
            bins full = {8'hff};
        }
    endgroup

    function new(string name = "dac_coverage_collector", uvm_component parent = null);
        super.new(name, parent);
        cg = new();
    endfunction

    function void note(
        bit en0, bit ac0, bit en1, bit ac1,
        bit [15:0] freq, bit [7:0] div,
        bit [7:0] dc0, bit [7:0] dc1
    );
        en[0] = en0;
        ac[0] = ac0;
        en[1] = en1;
        ac[1] = ac1;
        frequency = freq;
        clk_div = div;
        dc_hold[0] = dc0;
        dc_hold[1] = dc1;
    endfunction

    function void sample(int ch);
        kind = !en[ch] ? 2'd0 : (ac[ch] ? 2'd2 : 2'd1);
        dc_value = dc_hold[ch];
        cg.sample();
    endfunction

    function void report_phase(uvm_phase phase);
        real pct;
        pct = cg.get_coverage();
        `uvm_info(get_type_name(),
            $sformatf("COV m_scoreboard.cov.cg %0.2f", pct), UVM_LOW)
    endfunction

endclass
