// Programs two randomized AC settings and lets the scoreboard check the transition.
class dac_freq_change_test extends base_test;

    `uvm_component_utils(dac_freq_change_test)

    function new(string name = "dac_freq_change_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual task main_phase(uvm_phase phase);
        uvm_status_e status;
        virtual status_if system_clock_vif;
        int compared_frame_target;
        int compared_before_enable;
        int first_frequency_tuning_word;
        bit [3:0] amplitude_div_linear;
        bit [3:0] amplitude_div_log;
        bit [7:0] dacp_dc_value;
        bit [7:0] dacn_dc_value;
        bit [7:0] clk_div_value;
        bit dacp_power;
        bit dacn_power;
        bit [15:0] frequency_tuning_word;
        bit dsm_enable;
        bit [15:0] enable_written;
        int setting_index;

        phase.raise_objection(this);
        system_clock_vif = m_top_cfg.vif_status;
        first_frequency_tuning_word = 0;

        for (setting_index = 0; setting_index < 2; setting_index++) begin
            if (!std::randomize(
                amplitude_div_linear,
                amplitude_div_log,
                dacp_dc_value,
                dacn_dc_value,
                clk_div_value,
                dacp_power,
                dacn_power,
                frequency_tuning_word,
                dsm_enable
            ) with {
                frequency_tuning_word != 16'h0000;
                setting_index == 0 || frequency_tuning_word != first_frequency_tuning_word;
            })
                `uvm_fatal(get_type_name(), "AC setting randomization failed")

            if (setting_index == 0)
                first_frequency_tuning_word = frequency_tuning_word;

            enable_written = 16'h000F;
            enable_written[4] = dsm_enable;

            regmodel.DAC.AC_CONFIG.write(status, {8'h00, amplitude_div_log, amplitude_div_linear});
            regmodel.DAC.DACP_DC_VALUE.write(status, dacp_dc_value);
            regmodel.DAC.DACN_DC_VALUE.write(status, dacn_dc_value);
            regmodel.DAC.CLK_DIV.write(status, clk_div_value);
            regmodel.DAC.STATUS.write(status, {14'h0000, dacn_power, dacp_power});
            regmodel.DAC.FREQUENCY.write(status, frequency_tuning_word);
            compared_before_enable = m_scoreboard.compared;
            regmodel.DAC.ENABLE.write(status, enable_written);

            compared_frame_target = compared_before_enable + 4;
            repeat (8000) begin
                @(posedge system_clock_vif.sys_clk);
                if (m_scoreboard.compared >= compared_frame_target)
                    break;
            end
            if (m_scoreboard.compared < compared_frame_target)
                `uvm_error(get_type_name(), $sformatf(
                    "saw %0d DAC samples, wanted %0d",
                    m_scoreboard.compared, compared_frame_target))
        end

        phase.drop_objection(this);
    endtask

endclass
