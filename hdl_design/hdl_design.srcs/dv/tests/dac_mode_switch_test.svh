// Switches AC to DC and back while DAC frames are running.
class dac_mode_switch_test extends base_test;

    `uvm_component_utils(dac_mode_switch_test)

    function new(string name = "dac_mode_switch_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual task main_phase(uvm_phase phase);
        phase.raise_objection(this);
        write_ac(16'h00F8, 16'd4096);
        wait_samples(4);
        // DC sends the switchover frame and then stops.
        write_dc(8'h11, 8'h22);
        write_ac(16'h00F8, 16'd8192);
        wait_samples(4);
        phase.drop_objection(this);
    endtask

    task write_ac(bit [15:0] ac_config, bit [15:0] frequency);
        uvm_status_e status;
        regmodel.DAC.AC_CONFIG.write(status, ac_config);
        regmodel.DAC.FREQUENCY.write(status, frequency);
        regmodel.DAC.ENABLE.write(status, 16'h000F);
    endtask

    task write_dc(bit [7:0] dacp, bit [7:0] dacn);
        uvm_status_e status;
        regmodel.DAC.DACP_DC_VALUE.write(status, dacp);
        regmodel.DAC.DACN_DC_VALUE.write(status, dacn);
        regmodel.DAC.ENABLE.write(status, 16'h0005);
    endtask

    task wait_samples(int n);
        int need;
        virtual status_if vif;
        need = m_scoreboard.compared + n;
        vif = m_top_cfg.vif_status;
        repeat (8000) begin
            @(posedge vif.sys_clk);
            if (m_scoreboard.compared >= need)
                return;
        end
        `uvm_error(get_type_name(), $sformatf(
            "saw %0d DAC samples, wanted %0d",
            m_scoreboard.compared, need))
    endtask

endclass
