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

    function new(string name = "dac_reg_predictor", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        add_buffered(AC_CONFIG_ADDR);
        add_buffered(DACP_DC_VALUE_ADDR);
        add_buffered(DACN_DC_VALUE_ADDR);
        add_buffered(CLK_DIV_ADDR);
        add_buffered(STATUS_ADDR);
        add_buffered(FREQUENCY_ADDR);
    endfunction

endclass : dac_reg_predictor
