// ADC register predictor. Buffered registers commit when ADC_CTRL is written.
class adc_reg_predictor extends spi_reg_predictor;

    `uvm_component_utils(adc_reg_predictor)

    // SPI word addresses in adc_regs. ADC_CTRL holds START_CONVERSION.
    localparam int SH_CTRL_ADDR   = 'h4000;
    localparam int INT1_CTRL_ADDR = 'h4001;
    localparam int INT2_CTRL_ADDR = 'h4002;
    localparam int FFT_CTRL_ADDR  = 'h4003;
    localparam int ADC_CTRL_ADDR  = 'h4004;

    function new(string name = "adc_reg_predictor", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        add_buffered(SH_CTRL_ADDR);
        add_buffered(INT1_CTRL_ADDR);
        add_buffered(INT2_CTRL_ADDR);
        add_buffered(FFT_CTRL_ADDR);
        set_trigger(ADC_CTRL_ADDR);
    endfunction

endclass : adc_reg_predictor
