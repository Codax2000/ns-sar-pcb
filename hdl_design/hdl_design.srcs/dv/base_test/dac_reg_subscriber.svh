// DAC register subscriber. Buffered registers commit when ENABLE is written.
class dac_reg_subscriber extends spi_reg_subscriber;

    `uvm_component_utils(dac_reg_subscriber)

    // SPI word addresses in dac_regs. ENABLE is the buffer trigger and is not buffered.
    localparam int AC_CONFIG_ADDR     = 0;
    localparam int DACP_DC_VALUE_ADDR = 1;
    localparam int DACN_DC_VALUE_ADDR = 2;
    localparam int CLK_DIV_ADDR       = 3;
    localparam int STATUS_ADDR        = 4;
    localparam int FREQUENCY_ADDR     = 5;
    localparam int ENABLE_ADDR        = 6;

    dac_regs regmodel;

    function new(string name = "dac_reg_subscriber", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        if (! $cast(regmodel, m_ral))
            `uvm_fatal(get_full_name(), "Incorrect register model specified in uvm_config_db. dac_reg_subscriber requires dac_regs.");

        m_splitter.add_double_buffered_register(AC_CONFIG_ADDR);
        m_splitter.add_double_buffered_register(DACP_DC_VALUE_ADDR);
        m_splitter.add_double_buffered_register(DACN_DC_VALUE_ADDR);
        m_splitter.add_double_buffered_register(CLK_DIV_ADDR);
        m_splitter.add_double_buffered_register(STATUS_ADDR);
        m_splitter.add_double_buffered_register(FREQUENCY_ADDR);
    endfunction

    virtual task reset_phase(uvm_phase phase);
        regmodel.print();
    endtask

    // Commits pending writes, then restores hardware-written STATUS.dsm_locked.
    virtual function void update_double_buffered_register();
        uvm_reg_data_t locked;
        locked = regmodel.STATUS.dsm_locked.get_mirrored_value();
        super.update_double_buffered_register();
        void'(regmodel.STATUS.dsm_locked.predict(locked));
    endfunction

    // t is one split SPI word. A write to ENABLE commits the buffered registers.
    virtual function void write(spi_packet t);
        bit [14:0] address;
        address = {t.mosi[0][6:0], t.mosi[1]};
        if (!t.mosi[0][7] && (address == ENABLE_ADDR))
            update_double_buffered_register();
        super.write(t);
    endfunction : write

endclass : dac_reg_subscriber