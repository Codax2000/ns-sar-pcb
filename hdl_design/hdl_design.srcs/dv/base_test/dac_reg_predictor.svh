// DAC register predictor. Buffered registers commit when ENABLE is written.
class dac_reg_predictor extends spi_reg_predictor;

    `uvm_component_utils(dac_reg_predictor)

    // SPI word addresses in dac_regs. ENABLE is the buffer trigger.
    localparam int AC_CONFIG_ADDR     = 0;
    localparam int DACP_DC_VALUE_ADDR = 1;
    localparam int DACN_DC_VALUE_ADDR = 2;
    localparam int CLK_DIV_ADDR       = 3;
    localparam int STATUS_ADDR        = 4;
    localparam int FREQUENCY_ADDR     = 5;

    dac_regs regmodel;

    function new(string name = "dac_reg_predictor", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!$cast(regmodel, m_ral))
            `uvm_fatal(get_full_name(), "dac_reg_predictor requires dac_regs")
        add_buffered(AC_CONFIG_ADDR);
        add_buffered(DACP_DC_VALUE_ADDR);
        add_buffered(DACN_DC_VALUE_ADDR);
        add_buffered(CLK_DIV_ADDR);
        add_buffered(STATUS_ADDR);
        add_buffered(FREQUENCY_ADDR);
    endfunction

    virtual task reset_phase(uvm_phase phase);
        regmodel.print();
    endtask

    // dsm_locked is written by hardware. Restore it after the STATUS word lands.
    virtual function void publish(spi_packet t);
        uvm_reg_data_t locked;
        bit status_write;
        status_write = !t.mosi[0][7] &&
            ({t.mosi[0][6:0], t.mosi[1]} == STATUS_ADDR);
        if (status_write)
            locked = regmodel.STATUS.dsm_locked.get_mirrored_value();
        super.publish(t);
        if (status_write)
            void'(regmodel.STATUS.dsm_locked.predict(locked));
    endfunction

endclass : dac_reg_predictor
