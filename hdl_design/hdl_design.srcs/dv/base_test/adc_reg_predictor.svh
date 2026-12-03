// ADC register predictor.
class adc_reg_predictor extends spi_reg_predictor;

    `uvm_component_utils(adc_reg_predictor)

    function new(string name = "adc_reg_predictor", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

endclass : adc_reg_predictor
