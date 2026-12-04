// Writes and reads DAC registers, ADC registers, and ADC memory.
// DAC compares print the register, byte address, expected word, and
// observed word. ADC mismatches are reported the same way.
class dac_adc_rw_test extends base_test;

    `uvm_component_utils(dac_adc_rw_test)

    function new(string name = "dac_adc_rw_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual task main_phase(uvm_phase phase);
        phase.raise_objection(this);
        access_dac();
        access_adc();
        access_adc_mem();
        phase.drop_objection(this);
    endtask

    // STATUS is not buffered, so a read returns the write.
    // The other registers commit when ENABLE is written.
    task access_dac();
        write_reg(regmodel.DAC.STATUS, 16'h0003);
        read_dac("STATUS", regmodel.DAC.STATUS, 16'h0003);
        write_reg(regmodel.DAC.STATUS, 16'h0000);
        read_dac("STATUS", regmodel.DAC.STATUS, 16'h0000);

        write_reg(regmodel.DAC.AC_CONFIG, 16'h0012);
        write_reg(regmodel.DAC.DACP_DC_VALUE, 16'h0034);
        write_reg(regmodel.DAC.DACN_DC_VALUE, 16'h0056);
        write_reg(regmodel.DAC.CLK_DIV, 16'h0007);
        write_reg(regmodel.DAC.FREQUENCY, 16'h1234);
        write_reg(regmodel.DAC.ENABLE, 16'h0000);

        read_dac("AC_CONFIG", regmodel.DAC.AC_CONFIG, 16'h0012);
        read_dac("DACP_DC_VALUE", regmodel.DAC.DACP_DC_VALUE, 16'h0034);
        read_dac("DACN_DC_VALUE", regmodel.DAC.DACN_DC_VALUE, 16'h0056);
        read_dac("CLK_DIV", regmodel.DAC.CLK_DIV, 16'h0007);
        read_dac("FREQUENCY", regmodel.DAC.FREQUENCY, 16'h1234);
        read_dac("ENABLE", regmodel.DAC.ENABLE, 16'h0000);
    endtask

    // SH_CTRL through FFT_CTRL commit when ADC_CTRL is written.
    // Tied inputs: SYNC_RESET_RB = 1, MAIN_STATE_RB = 4'h5,
    // N_VALID_SAMPLES = 15'h1234, PREVIOUS_CONVERSION hwset = 1,
    // START_CONVERSION.hwclr = 0.
    task access_adc();
        write_reg(regmodel.ADC.SH_CTRL, 16'hA55A);
        write_reg(regmodel.ADC.INT1_CTRL, 16'h5AA5);
        write_reg(regmodel.ADC.INT2_CTRL, 16'h0FF0);
        write_reg(regmodel.ADC.FFT_CTRL, 16'hBEEF);

        read_adc("ADC_CTRL", regmodel.ADC.ADC_CTRL, 16'h0016);
        read_adc("STATUS", regmodel.ADC.STATUS, 16'h9234);

        // Writing 1 to START_CONVERSION commits the configuration.
        write_reg(regmodel.ADC.ADC_CTRL, 16'h0001);
        read_adc("SH_CTRL", regmodel.ADC.SH_CTRL, 16'hA55A);
        read_adc("INT1_CTRL", regmodel.ADC.INT1_CTRL, 16'h5AA5);
        read_adc("INT2_CTRL", regmodel.ADC.INT2_CTRL, 16'h0FF0);
        read_adc("FFT_CTRL", regmodel.ADC.FFT_CTRL, 16'hBEEF);
        read_adc("ADC_CTRL", regmodel.ADC.ADC_CTRL, 16'h0017);
    endtask

    // simple_data_mem returned DEAF then CAFE. Other words are 0.
    task access_adc_mem();
        read_mem(0, 16'hDEAF);
        read_mem(1, 16'hCAFE);
        read_mem(2, 16'h0000);
    endtask

    task write_reg(uvm_reg rg, bit [15:0] data);
        uvm_status_e status;
        rg.write(status, data);
    endtask

    task read_dac(string name, uvm_reg rg, bit [15:0] expected);
        uvm_status_e status;
        uvm_reg_data_t got;
        uvm_reg_addr_t addr;
        rg.read(status, got);
        addr = rg.get_address();
        if (status != UVM_IS_OK || got[15:0] !== expected)
            `uvm_error(get_type_name(), $sformatf(
                "DAC %s addr 0x%04h expected 0x%04h observed 0x%04h",
                name, addr, expected, got[15:0]))
    endtask

    task read_adc(string name, uvm_reg rg, bit [15:0] expected);
        uvm_status_e status;
        uvm_reg_data_t got;
        uvm_reg_addr_t addr;
        rg.read(status, got);
        addr = rg.get_address();
        if (status != UVM_IS_OK || got[15:0] !== expected)
            `uvm_error(get_type_name(), $sformatf(
                "ADC %s addr 0x%04h expected 0x%04h observed 0x%04h",
                name, addr, expected, got[15:0]))
    endtask

    task read_mem(int unsigned index, bit [15:0] expected);
        uvm_status_e status;
        uvm_reg_data_t got;
        uvm_reg_addr_t addr;
        regmodel.ADC.ADC_OUTPUT_MEM.m_mem.read(status, index, got);
        addr = regmodel.ADC.ADC_OUTPUT_MEM.m_mem.get_address(index);
        if (status != UVM_IS_OK || got[15:0] !== expected)
            `uvm_error(get_type_name(), $sformatf(
                "ADC memory[%0d] addr 0x%04h expected 0x%04h observed 0x%04h",
                index, addr, expected, got[15:0]))
    endtask

endclass
