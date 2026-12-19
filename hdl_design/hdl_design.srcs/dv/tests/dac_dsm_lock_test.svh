// Checks that STATUS.dsm_locked stays 0 through frame 950 and reads 1 after 60 more frames.
class dac_dsm_lock_test extends base_test;

    `uvm_component_utils(dac_dsm_lock_test)

    function new(string name = "dac_dsm_lock_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual task main_phase(uvm_phase phase);
        uvm_status_e status;
        uvm_reg_data_t status_readback;
        virtual status_if system_clock_vif;
        virtual spi_if dac_output_vif;
        int dac_output_frame_count;
        int frames_after_lock_check;
        bit [3:0] amplitude_div_linear;
        bit [3:0] amplitude_div_log;
        bit [7:0] dacp_dc_value;
        bit [7:0] dacn_dc_value;
        bit [7:0] clk_div_value;
        bit dacp_power;
        bit dacn_power;
        bit [15:0] frequency_tuning_word;
        bit dacp_enable;
        bit dacn_enable;
        bit [15:0] enable_written;

        phase.raise_objection(this);
        system_clock_vif = m_top_cfg.vif_status;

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
            dacn_enable
        ) with {
            frequency_tuning_word != 16'h0000;
            dacp_enable || dacn_enable;
        })
            `uvm_fatal(get_type_name(), "DSM lock setting randomization failed")

        enable_written = 16'h0010;
        if (dacp_enable)
            enable_written[1:0] = 2'b11;
        if (dacn_enable)
            enable_written[3:2] = 2'b11;

        if (dacp_enable)
            dac_output_vif = m_top_cfg.vif_dacp;
        else
            dac_output_vif = m_top_cfg.vif_dacn;

        regmodel.DAC.AC_CONFIG.write(status, {8'h00, amplitude_div_log, amplitude_div_linear});
        regmodel.DAC.DACP_DC_VALUE.write(status, dacp_dc_value);
        regmodel.DAC.DACN_DC_VALUE.write(status, dacn_dc_value);
        regmodel.DAC.CLK_DIV.write(status, clk_div_value);
        regmodel.DAC.STATUS.write(status, {14'h0000, dacn_power, dacp_power});
        regmodel.DAC.FREQUENCY.write(status, frequency_tuning_word);
        regmodel.DAC.ENABLE.write(status, enable_written);

        dac_output_frame_count = 0;
        fork
            begin
                while (dac_output_frame_count < 950) begin
                    @(posedge dac_output_vif.csb_obs);
                    dac_output_frame_count++;
                end
            end
            begin
                while (dac_output_frame_count < 950) begin
                    regmodel.DAC.STATUS.read(status, status_readback);
                    if (status_readback[4] != 1'b0)
                        `uvm_error(get_type_name(), $sformatf(
                            "STATUS.dsm_locked read %0d at DAC output frame %0d, expected 0",
                            status_readback[4], dac_output_frame_count))
                end
            end
            begin
                repeat (2000000) @(posedge system_clock_vif.sys_clk);
                `uvm_fatal(get_type_name(), $sformatf(
                    "DAC output frame count stuck at %0d before 950",
                    dac_output_frame_count))
            end
        join_any
        disable fork;

        frames_after_lock_check = 0;
        while (frames_after_lock_check < 60) begin
            @(posedge dac_output_vif.csb_obs);
            frames_after_lock_check++;
        end

        regmodel.DAC.STATUS.dsm_locked.predict(1'b1);
        regmodel.DAC.STATUS.read(status, status_readback);
        if (status_readback[4] != 1'b1)
            `uvm_error(get_type_name(), $sformatf(
                "STATUS.dsm_locked readback %0d, predicted 1",
                status_readback[4]))

        phase.drop_objection(this);
    endtask

endclass
