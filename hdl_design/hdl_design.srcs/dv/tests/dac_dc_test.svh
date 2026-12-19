// Writes 500 randomized DAC settings. At least one is DC mode.
class dac_dc_test extends base_test;

    `uvm_component_utils(dac_dc_test)

    function new(string name = "dac_dc_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual task main_phase(uvm_phase phase);
        uvm_status_e status;
        virtual status_if system_clock_vif;
        int setting_index;
        int compared_frame_target;
        int saw_dc_mode_setting;
        bit [3:0] amplitude_div_linear;
        bit [3:0] amplitude_div_log;
        bit [7:0] dacp_dc_value;
        bit [7:0] dacn_dc_value;
        bit [7:0] clk_div_value;
        bit dacp_power;
        bit dacn_power;
        bit [15:0] frequency_tuning_word;
        bit dacp_enable;
        bit dacp_ac_mode;
        bit dacn_enable;
        bit dacn_ac_mode;
        bit dsm_enable;
        bit [15:0] enable_written;

        phase.raise_objection(this);
        system_clock_vif = m_top_cfg.vif_status;
        saw_dc_mode_setting = 0;

        for (setting_index = 0; setting_index < 500; setting_index++) begin
            if (!std::randomize(
                amplitude_div_linear,
                amplitude_div_log,
                dacp_dc_value,
                dacn_dc_value,
                clk_div_value,
                dacp_power,
                dacn_power,
                frequency_tuning_word,
                dacp_enable,
                dacp_ac_mode,
                dacn_enable,
                dacn_ac_mode,
                dsm_enable
            ) with {
                // Last write is DC if none of the earlier writes were.
                (setting_index < 499 || saw_dc_mode_setting) ||
                    (dacp_ac_mode == 1'b0 || dacn_ac_mode == 1'b0);
            })
                `uvm_fatal(get_type_name(), "DAC setting randomization failed")

            if (dacp_ac_mode == 1'b0 || dacn_ac_mode == 1'b0)
                saw_dc_mode_setting = 1;

            enable_written = '0;
            enable_written[0] = dacp_enable;
            enable_written[1] = dacp_ac_mode;
            enable_written[2] = dacn_enable;
            enable_written[3] = dacn_ac_mode;
            enable_written[4] = dsm_enable;

            regmodel.DAC.AC_CONFIG.write(status, {8'h00, amplitude_div_log, amplitude_div_linear});
            regmodel.DAC.DACP_DC_VALUE.write(status, dacp_dc_value);
            regmodel.DAC.DACN_DC_VALUE.write(status, dacn_dc_value);
            regmodel.DAC.CLK_DIV.write(status, clk_div_value);
            regmodel.DAC.STATUS.write(status, {14'h0000, dacn_power, dacp_power});
            regmodel.DAC.FREQUENCY.write(status, frequency_tuning_word);
            compared_frame_target = m_scoreboard.compared + 2;
            if ((dacp_enable && dacp_ac_mode && frequency_tuning_word != 0) ||
                (dacn_enable && dacn_ac_mode && frequency_tuning_word != 0))
                compared_frame_target = m_scoreboard.compared + 4;
            regmodel.DAC.ENABLE.write(status, enable_written);

            repeat (8000) begin
                @(posedge system_clock_vif.sys_clk);
                if (m_scoreboard.compared >= compared_frame_target)
                    break;
            end
            if (m_scoreboard.compared < compared_frame_target)
                `uvm_error(get_type_name(), $sformatf(
                    "setting %0d saw %0d DAC samples, wanted %0d",
                    setting_index, m_scoreboard.compared, compared_frame_target))
        end

        if (!saw_dc_mode_setting)
            `uvm_error(get_type_name(), "no randomized setting used DC mode")

        phase.drop_objection(this);
    endtask

endclass
