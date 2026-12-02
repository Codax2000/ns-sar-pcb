// Checks DAC5311 frames against the reference model.
class dac_scoreboard extends uvm_component;

    `uvm_component_utils(dac_scoreboard)

    uvm_analysis_imp_dacp #(spi_packet, dac_scoreboard) dacp_ap;
    uvm_analysis_imp_dacn #(spi_packet, dac_scoreboard) dacn_ap;
    uvm_analysis_imp_reg  #(spi_packet, dac_scoreboard) reg_ap;

    dac_regs regmodel;
    dac_coverage_collector cov;
    int compared;

    localparam int ENABLE_ADDR = 6;

    dac_ref_model mdl;
    int seq_p[$];
    int seq_n[$];
    int ix[2];
    bit live[2];
    bit stream[2];
    bit pend[2];
    bit saw_old[2];
    bit saw_trunc[2];
    bit have_old[2];
    int old_hold[2];
    int sw[2];
    bit mode_en[2];
    bit mode_ac[2];

    function new(string name = "dac_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        dacp_ap = new("dacp_ap", this);
        dacn_ap = new("dacn_ap", this);
        reg_ap = new("reg_ap", this);
        mdl = new();
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        cov = dac_coverage_collector::type_id::create("cov", this);
    endfunction

    function void write_dacp(spi_packet t);
        on_frame(0, t);
    endfunction

    function void write_dacn(spi_packet t);
        on_frame(1, t);
    endfunction

    // Only an ENABLE write arms a new mode. Other registers come from the mirror.
    function void write_reg(spi_packet t);
        bit [14:0] address;
        if (t.mosi.size() < 2 || t.mosi[0][7])
            return;
        address = {t.mosi[0][6:0], t.mosi[1]};
        if (address == ENABLE_ADDR)
            arm();
    endfunction

    function void arm();
        int ch;
        int hold[2];
        bit keep[2];
        for (ch = 0; ch < 2; ch++) begin
            keep[ch] = live[ch] && stream[ch];
            if (keep[ch])
                hold[ch] = at(ch, ix[ch]);
        end
        mdl = new();
        seq_p.delete();
        seq_n.delete();
        load_mirror();
        mdl.get_reset(DACP);
        for (ch = 0; ch < 2; ch++) begin
            sw[ch] = switch_of(ch);
            have_old[ch] = keep[ch];
            old_hold[ch] = hold[ch];
            pend[ch] = 1;
            saw_old[ch] = 0;
            saw_trunc[ch] = 0;
            ix[ch] = 0;
        end
        cov.note(
            mode_en[0], mode_ac[0], mode_en[1], mode_ac[1],
            regmodel.FREQUENCY.frequency.get_mirrored_value(),
            regmodel.CLK_DIV.clk_div_value.get_mirrored_value(),
            regmodel.DACP_DC_VALUE.dc_value.get_mirrored_value(),
            regmodel.DACN_DC_VALUE.dc_value.get_mirrored_value()
        );
    endfunction

    function void on_frame(int ch, spi_packet t);
        int got;
        string who;
        string how;
        who = ch ? "DACN" : "DACP";
        if (!live[ch] && !pend[ch])
            return;
        if (t.truncated) begin
            if (!pend[ch] || saw_old[ch] || saw_trunc[ch])
                `uvm_error(get_type_name(),
                    $sformatf("%s truncated frame", who))
            else
                saw_trunc[ch] = 1;
            return;
        end
        if (t.mosi.size() != 2)
            return;
        got = code(t);
        if (!pend[ch]) begin
            if (!stream[ch]) begin
                `uvm_error(get_type_name(),
                    $sformatf("%s extra frame %0d", who, got))
                return;
            end
            if (got != at(ch, ix[ch]))
                `uvm_error(get_type_name(), $sformatf(
                    "%s got %0d expected %0d", who, got, at(ch, ix[ch])))
            else begin
                ix[ch]++;
                compared++;
                cov.sample(ch);
            end
            return;
        end
        if (got == sw[ch]) begin
            if (saw_old[ch])
                how = "after one old frame";
            else if (saw_trunc[ch])
                how = "after truncated frame";
            else
                how = "immediate";
            `uvm_info(get_type_name(),
                $sformatf("%s switchover %s (%0d)", who, how, got), UVM_LOW)
            pend[ch] = 0;
            saw_old[ch] = 0;
            saw_trunc[ch] = 0;
            have_old[ch] = 0;
            live[ch] = 1;
            stream[ch] = mode_ac[ch];
            ix[ch] = 1;
            compared++;
            cov.sample(ch);
            return;
        end
        if (have_old[ch] && !saw_old[ch] && !saw_trunc[ch] &&
                got == old_hold[ch]) begin
            saw_old[ch] = 1;
            compared++;
            return;
        end
        `uvm_error(get_type_name(), $sformatf(
            "%s got %0d, switchover is %0d", who, got, sw[ch]))
    endfunction

    function int code(spi_packet t);
        bit [15:0] frame;
        frame = {t.mosi[0], t.mosi[1]};
        if (frame[15:14] == 2'b01)
            return -1;
        if (frame[15:14] == 2'b10)
            return -2;
        return int'(frame[13:6]);
    endfunction

    function int at(int ch, int n);
        while (seq_p.size() <= n) begin
            seq_p.push_back(mdl.get_next_value(DACP));
            seq_n.push_back(mdl.get_next_value(DACN));
        end
        return ch ? seq_n[n] : seq_p[n];
    endfunction

    function int switch_of(int ch);
        bit power;
        if (!mode_en[ch]) begin
            power = ch ? regmodel.STATUS.dacn_power.get_mirrored_value()
                       : regmodel.STATUS.dacp_power.get_mirrored_value();
            return power ? -2 : -1;
        end
        if (!mode_ac[ch]) begin
            if (ch == 0)
                return regmodel.DACP_DC_VALUE.dc_value.get_mirrored_value();
            return regmodel.DACN_DC_VALUE.dc_value.get_mirrored_value();
        end
        return at(ch, 0);
    endfunction

    function void load_mirror();
        dac_gen_param_t param;
        param.amplitude_div_linear =
            regmodel.AC_CONFIG.amplitude_div_linear.get_mirrored_value();
        param.amplitude_div_log =
            regmodel.AC_CONFIG.amplitude_div_log.get_mirrored_value();
        param.frequency = regmodel.FREQUENCY.frequency.get_mirrored_value();
        param.clk_div_value =
            regmodel.CLK_DIV.clk_div_value.get_mirrored_value();
        param.dsm_enable = regmodel.ENABLE.dsm_enable.get_mirrored_value();
        param.dc_value = regmodel.DACP_DC_VALUE.dc_value.get_mirrored_value();
        param.enable = regmodel.ENABLE.dacp_enable.get_mirrored_value();
        param.mode = regmodel.ENABLE.dacp_mode.get_mirrored_value();
        mdl.set_param(DACP, param);
        mode_en[0] = param.enable;
        mode_ac[0] = param.enable & param.mode;
        param.dc_value = regmodel.DACN_DC_VALUE.dc_value.get_mirrored_value();
        param.enable = regmodel.ENABLE.dacn_enable.get_mirrored_value();
        param.mode = regmodel.ENABLE.dacn_mode.get_mirrored_value();
        mdl.set_param(DACN, param);
        mode_en[1] = param.enable;
        mode_ac[1] = param.enable & param.mode;
    endfunction

endclass
