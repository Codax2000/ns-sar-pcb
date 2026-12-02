// Applies committed DAC registers to the reference model.
// After ENABLE, frames from the previous frequency may still arrive.
// A channel pair locks after each side matches two model samples in order.
// A sample that breaks that order restarts the search.
class dac_ref_subscriber extends uvm_subscriber #(spi_packet);

    `uvm_component_utils(dac_ref_subscriber)

    localparam int ENABLE_ADDR = 6;
    localparam int LOCK_AFTER = 2;
    localparam int MAX_MISSES = 8;
    localparam int MIN_PERIOD = 64;

    dac_regs regmodel;
    dac_ref_model model;
    virtual status_if vif;

    bit armed;
    bit channel_en [2];
    bit channel_ac [2];
    int dc_value [2];
    int exp_p [$];
    int exp_n [$];
    int step_i [2];
    bit locked;
    int misses;
    time last_time [2];
    time clk_period;

    function new(string name = "dac_ref_subscriber", uvm_component parent = null);
        super.new(name, parent);
        model = new();
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual status_if)::get(this, "", "vif", vif))
            `uvm_fatal(get_type_name(), "status_if not found")
    endfunction

    // Two rising edges. Later gaps are compared in these units.
    virtual task run_phase(uvm_phase phase);
        time t0;
        @(posedge vif.sys_clk);
        t0 = $time;
        @(posedge vif.sys_clk);
        clk_period = $time - t0;
    endtask

    // One split SPI word. Listeners on this port run in full-name order, so
    // this runs before uvm_reg_predictor. Buffered fields are already in the
    // mirror; ENABLE is taken from this packet.
    virtual function void write(spi_packet t);
        bit [14:0] address;
        bit [15:0] enable_word;
        address = {t.mosi[0][6:0], t.mosi[1]};
        if (t.mosi[0][7] || address != ENABLE_ADDR)
            return;
        enable_word = {t.mosi[2], t.mosi[3]};
        apply_committed(enable_word);
    endfunction

    // channel is DACP or DACN. got is the monitored integer.
    // Returns 1 when expected is the model value to compare.
    function bit prediction(dac_channel_e channel, int got, output int expected);
        int idx;
        idx = int'(channel);
        if (!armed || !channel_en[idx])
            return 0;
        if (!channel_ac[idx]) begin
            expected = dc_value[idx];
            return 1;
        end
        expected = at(idx, step_i[idx]);
        if (!locked && got != expected) begin
            step_i[0] = 0;
            step_i[1] = 0;
            misses++;
            if (misses == MAX_MISSES)
                `uvm_error(get_type_name(), $sformatf("%s did not resync", channel.name()))
            return 0;
        end
        step_i[idx]++;
        if (step_i[0] >= LOCK_AFTER && step_i[1] >= LOCK_AFTER)
            locked = 1;
        note_period(idx);
        return 1;
    endfunction

    function void apply_committed(bit [15:0] enable_word);
        load(dac_ref_model_pkg::DACP, enable_word);
        load(dac_ref_model_pkg::DACN, enable_word);
        model.get_reset(dac_ref_model_pkg::DACP);
        exp_p.delete();
        exp_n.delete();
        step_i[0] = 0;
        step_i[1] = 0;
        locked = 0;
        misses = 0;
        last_time[0] = 0;
        last_time[1] = 0;
        armed = 1;
    endfunction

    // ch selects DACP or DACN. Copies that channel's committed fields.
    // enable_word is the ENABLE register from the trigger packet.
    local function void load(dac_channel_e ch, bit [15:0] enable_word);
        dac_gen_param_t param;
        int idx;
        idx = int'(ch);
        param.amplitude_div_linear =
            regmodel.AC_CONFIG.amplitude_div_linear.get_mirrored_value();
        param.amplitude_div_log =
            regmodel.AC_CONFIG.amplitude_div_log.get_mirrored_value();
        param.frequency = regmodel.FREQUENCY.frequency.get_mirrored_value();
        param.clk_div_value = regmodel.CLK_DIV.clk_div_value.get_mirrored_value();
        param.dsm_enable = enable_word[4];
        if (ch == dac_ref_model_pkg::DACP) begin
            param.dc_value = regmodel.DACP_DC_VALUE.dc_value.get_mirrored_value();
            param.enable = enable_word[0];
            param.mode = enable_word[1];
        end
        else begin
            param.dc_value = regmodel.DACN_DC_VALUE.dc_value.get_mirrored_value();
            param.enable = enable_word[2];
            param.mode = enable_word[3];
        end
        channel_en[idx] = param.enable;
        channel_ac[idx] = param.enable & param.mode;
        dc_value[idx] = param.dc_value;
        model.set_param(ch, param);
    endfunction

    local function int at(int idx, int n);
        while (exp_p.size() <= n) begin
            exp_p.push_back(model.get_next_value(dac_ref_model_pkg::DACP));
            exp_n.push_back(model.get_next_value(dac_ref_model_pkg::DACN));
        end
        return idx ? exp_n[n] : exp_p[n];
    endfunction

    // idx is 0 for DACP and 1 for DACN.
    // Flags a gap shorter than one 16-bit DAC word (64 sysclks).
    local function void note_period(int idx);
        time gap;
        if (clk_period != 0 && last_time[idx] != 0) begin
            gap = $time - last_time[idx];
            if (gap < MIN_PERIOD * clk_period)
                `uvm_error(get_type_name(),
                    $sformatf("channel %0d period is %0t, clk %0t",
                        idx, gap, clk_period))
        end
        last_time[idx] = $time;
    endfunction

endclass
