// Programs two AC settings and lets the scoreboard check the transition.
class dac_freq_change_test extends base_test;

    `uvm_component_utils(dac_freq_change_test)

    function new(string name = "dac_freq_change_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual task main_phase(uvm_phase phase);
        phase.raise_objection(this);
        write_dac(16'h00F8, 16'd16384);
        wait_samples(4);
        write_dac(16'h00E4, 16'd4096);
        wait_samples(4);
        phase.drop_objection(this);
    endtask

    // ac_config is the AC_CONFIG word. frequency is the tuning word.
    task write_dac(bit [15:0] ac_config, bit [15:0] frequency);
        uvm_status_e status;
        regmodel.DAC.AC_CONFIG.write(status, ac_config);
        if (status != UVM_IS_OK)
            `uvm_error(get_type_name(), "AC_CONFIG write failed")
        regmodel.DAC.FREQUENCY.write(status, frequency);
        if (status != UVM_IS_OK)
            `uvm_error(get_type_name(), "FREQUENCY write failed")
        regmodel.DAC.ENABLE.write(status, 16'h000F);
        if (status != UVM_IS_OK)
            `uvm_error(get_type_name(), "ENABLE write failed")
        m_dac_ref.apply_committed();
    endtask

    // n is how many compared samples to wait for, counting both channels.
    // Polled on sysclk. wait() on a class member spins in zero time here.
    task wait_samples(int n);
        int need;
        virtual status_if vif;
        need = m_dac_scoreboard.compared + n;
        vif = m_top_cfg.vif_status;
        repeat (8000) begin
            @(posedge vif.sys_clk);
            if (m_dac_scoreboard.compared >= need)
                return;
        end
        `uvm_error(get_type_name(), $sformatf(
            "saw %0d DAC samples, wanted %0d",
            m_dac_scoreboard.compared, need))
    endtask

endclass
