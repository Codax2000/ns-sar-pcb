// Randomize the DAC registers, commit them with ENABLE, and read them back.
class reg_rw_test extends base_test;

    `uvm_component_utils(reg_rw_test)

    function new (string name = "reg_rw_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual task main_phase(uvm_phase phase);
        uvm_status_e status;
        uvm_reg_data_t ac_config_readback;
        uvm_reg_data_t dacp_dc_value_readback;
        uvm_reg_data_t dacn_dc_value_readback;
        uvm_reg_data_t clk_div_readback;
        uvm_reg_data_t status_readback;
        uvm_reg_data_t frequency_readback;
        uvm_reg_data_t enable_readback;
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
        bit [15:0] ac_config_written;
        bit [15:0] status_written;
        bit [15:0] enable_written;

        phase.raise_objection(this);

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
        ))
            `uvm_fatal(get_type_name(), "DAC register randomization failed")

        ac_config_written = {8'h00, amplitude_div_log, amplitude_div_linear};
        status_written = {14'h0000, dacn_power, dacp_power};
        enable_written = {11'h000, dsm_enable, dacn_ac_mode, dacn_enable, dacp_ac_mode, dacp_enable};

        regmodel.DAC.AC_CONFIG.write(status, ac_config_written);
        regmodel.DAC.DACP_DC_VALUE.write(status, dacp_dc_value);
        regmodel.DAC.DACN_DC_VALUE.write(status, dacn_dc_value);
        regmodel.DAC.CLK_DIV.write(status, clk_div_value);
        regmodel.DAC.STATUS.write(status, status_written);
        regmodel.DAC.FREQUENCY.write(status, frequency_tuning_word);
        regmodel.DAC.ENABLE.write(status, enable_written);

        regmodel.DAC.AC_CONFIG.read(status, ac_config_readback);
        regmodel.DAC.DACP_DC_VALUE.read(status, dacp_dc_value_readback);
        regmodel.DAC.DACN_DC_VALUE.read(status, dacn_dc_value_readback);
        regmodel.DAC.CLK_DIV.read(status, clk_div_readback);
        regmodel.DAC.STATUS.read(status, status_readback);
        regmodel.DAC.FREQUENCY.read(status, frequency_readback);
        regmodel.DAC.ENABLE.read(status, enable_readback);

        if (ac_config_readback[15:0] != ac_config_written)
            `uvm_error(get_type_name(), $sformatf(
                "AC_CONFIG readback 0x%04h, wrote 0x%04h",
                ac_config_readback[15:0], ac_config_written))
        if (dacp_dc_value_readback[7:0] != dacp_dc_value)
            `uvm_error(get_type_name(), $sformatf(
                "DACP_DC_VALUE readback 0x%02h, wrote 0x%02h",
                dacp_dc_value_readback[7:0], dacp_dc_value))
        if (dacn_dc_value_readback[7:0] != dacn_dc_value)
            `uvm_error(get_type_name(), $sformatf(
                "DACN_DC_VALUE readback 0x%02h, wrote 0x%02h",
                dacn_dc_value_readback[7:0], dacn_dc_value))
        if (clk_div_readback[7:0] != clk_div_value)
            `uvm_error(get_type_name(), $sformatf(
                "CLK_DIV readback 0x%02h, wrote 0x%02h",
                clk_div_readback[7:0], clk_div_value))
        if (status_readback[1:0] != status_written[1:0])
            `uvm_error(get_type_name(), $sformatf(
                "STATUS power readback 0x%0h, wrote 0x%0h",
                status_readback[1:0], status_written[1:0]))
        if (frequency_readback[15:0] != frequency_tuning_word)
            `uvm_error(get_type_name(), $sformatf(
                "FREQUENCY readback 0x%04h, wrote 0x%04h",
                frequency_readback[15:0], frequency_tuning_word))
        if (enable_readback[4:0] != enable_written[4:0])
            `uvm_error(get_type_name(), $sformatf(
                "ENABLE readback 0x%04h, wrote 0x%04h",
                enable_readback[15:0], enable_written))

        phase.drop_objection(this);
    endtask

endclass
