// ADC register predictor.
class adc_reg_predictor extends spi_reg_predictor;

    `uvm_component_utils(adc_reg_predictor)

    adc_regs regmodel;

    function new(string name = "adc_reg_predictor", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!$cast(regmodel, m_ral))
            `uvm_fatal(get_full_name(), "adc_reg_predictor requires adc_regs")
    endfunction

    virtual task reset_phase(uvm_phase phase);
        regmodel.print();
    endtask

endclass : adc_reg_predictor
