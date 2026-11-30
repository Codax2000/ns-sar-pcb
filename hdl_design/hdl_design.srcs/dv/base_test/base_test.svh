/**
Class: base_test

Instantiates ADC environment and builds up environment config. Child classes
of this test should by default extend main_phase instead of run_phase, since <adc_env> deals with
reset behavior.
*/
class base_test extends uvm_test;

    `uvm_component_utils(base_test)

    // Variable: regmodel
    // Top-level RAL model
    chip_top regmodel;

    // Environment configuration objects
    spi_env_cfg #(adc_regs) m_adc_spi_env_cfg;
    spi_env_cfg #(dac_regs) m_dac_spi_env_cfg;

    // Agent configurations
    spi_agent_cfg                  m_adc_spi_agent_cfg;
    spi_agent_cfg                  m_dac_spi_agent_cfg;
    dac5311_agent_cfg              m_dacp_agent_cfg;
    dac5311_agent_cfg              m_dacn_agent_cfg;
    oscillator_agent_cfg           m_clk_agent_cfg;
    bit_bus_agent_cfg #(.WIDTH(1)) m_reset_agent_cfg;

    // Environments for different agents
    spi_env #(adc_regs) m_adc_spi_env;
    spi_env #(dac_regs) m_dac_spi_env;
    dac5311_agent m_dacp_agent;
    dac5311_agent m_dacn_agent;
    dac_output_subscriber m_dac_output;
    dac_ref_subscriber m_dac_ref;
    dac_scoreboard m_dac_scoreboard;

    // Agents for clock and reset
    bit_bus_agent #(.WIDTH(1))           m_reset_agent;
    oscillator_agent                     m_clk_agent;

    // Variable: m_top_cfg
    // The toplevel configuration object containing virtual interfaces and proxies.
    tb_top_cfg    m_top_cfg;

    // Variable: m_base_test_cfg
    // The base test configuration, controlling non-random values.
    base_test_cfg m_base_test_cfg;

    // Variable: vif_status
    // The status interface used to monitor things at the analog-digital boundary.
    // It's entirely possible this will be unused, since everything is achievable through the
    // uvm_hdl_* macros, but could be useful anyway, even if it\'s empty.
    virtual status_if vif_status;

    function new (string name = "base_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        uvm_factory factory;

        if (!uvm_config_db #(tb_top_cfg)::get(this, "*", "tb_top_cfg", m_top_cfg))
            `uvm_fatal("TB_TOP", "Could not attach top-level configuration")
            
        build_chip_ral();
        create_base_test_config();
        create_agent_configs();

        // Set env configs into config_db for spi_env to retrieve
        uvm_config_db #(spi_env_cfg #(adc_regs))::set(this, "m_adc_spi_env", "cfg", m_adc_spi_env_cfg);
        uvm_config_db #(spi_env_cfg #(dac_regs))::set(this, "m_dac_spi_env", "cfg", m_dac_spi_env_cfg);
        uvm_config_db #(oscillator_agent_cfg)::set(this, "m_clk_agent", "cfg", m_clk_agent_cfg);
        uvm_config_db #(bit_bus_agent_cfg #(1))::set(this, "m_reset_agent", "cfg", m_reset_agent_cfg);
        uvm_config_db #(dac5311_agent_cfg)::set(this, "m_dacp_agent", "cfg", m_dacp_agent_cfg);
        uvm_config_db #(dac5311_agent_cfg)::set(this, "m_dacn_agent", "cfg", m_dacn_agent_cfg);
        uvm_config_db #(virtual status_if)::set(this, "m_dac_ref", "vif", m_top_cfg.vif_status);

        // Create agents and environments
        m_reset_agent = bit_bus_agent #(.WIDTH(1))::type_id::create("m_reset_agent", this);
        m_clk_agent = oscillator_agent::type_id::create("m_clk_agent", this);
        
        factory = uvm_factory::get();
        factory.set_inst_override_by_type(
            .original_type(spi_reg_subscriber::get_type()),
            .override_type(adc_reg_subscriber::get_type()),
            .full_inst_path("uvm_test_top.m_adc_spi_env.m_interposer")
        );
        factory.set_inst_override_by_type(
            .original_type(spi_reg_subscriber::get_type()),
            .override_type(dac_reg_subscriber::get_type()),
            .full_inst_path("uvm_test_top.m_dac_spi_env.m_interposer")
        );
        m_adc_spi_env = spi_env #(adc_regs)::type_id::create("m_adc_spi_env", this);
        m_dac_spi_env = spi_env #(dac_regs)::type_id::create("m_dac_spi_env", this);
        m_dacp_agent = dac5311_agent::type_id::create("m_dacp_agent", this);
        m_dacn_agent = dac5311_agent::type_id::create("m_dacn_agent", this);
        m_dac_output = dac_output_subscriber::type_id::create("m_dac_output", this);
        m_dac_ref = dac_ref_subscriber::type_id::create("m_dac_ref", this);
        m_dac_scoreboard = dac_scoreboard::type_id::create("m_dac_scoreboard", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        m_dacp_agent.monitor.mon_analysis_port.connect(m_dac_output.analysis_export);
        m_dacn_agent.monitor.mon_analysis_port.connect(m_dac_output.analysis_export);
        m_dac_ref.regmodel = m_dac_spi_env.regmodel;
        m_dac_scoreboard.predictor = m_dac_ref;
        // After the reg subscriber, so the mirror is committed before set_param.
        m_dac_spi_env.m_packet_splitter.ap.connect(m_dac_ref.analysis_export);
        m_dacp_agent.monitor.mon_analysis_port.connect(m_dac_scoreboard.analysis_export);
        m_dacn_agent.monitor.mon_analysis_port.connect(m_dac_scoreboard.analysis_export);
    endfunction

    // Function: create_base_test_config
    // Very similar to the ADC environment\'s <adc_env:create_configs> call. Should
    // be overridden by subclasses to change any test-level configuration values,
    // such as SVA checking on the agent interfaces.
    virtual function void create_base_test_config();
        m_base_test_cfg = base_test_cfg::type_id::create("m_base_test_cfg");

        m_base_test_cfg.checks_enable = 1;
        m_base_test_cfg.coverage_enable = 1;
        m_base_test_cfg.spi_clk_frequency = 2e6; // 2 MHz for now
        m_base_test_cfg.system_clk_frequency = int'(10e6); // 10 MHz crystal oscillator
        m_base_test_cfg.reset_duration = 500e-9; // 500ns reset pulse
    endfunction

    // Function: create_agent_configs
    // Creates and configures the SPI agent and environment configuration objects.
    virtual function void create_agent_configs();

        // ADC SPI Environment Config
        m_adc_spi_agent_cfg = spi_agent_cfg::type_id::create("m_adc_spi_agent_cfg");
        m_adc_spi_agent_cfg.vif = m_top_cfg.vif_adc_spi;
        m_adc_spi_agent_cfg.is_active = UVM_ACTIVE;
        m_adc_spi_agent_cfg.checks_enable = m_base_test_cfg.checks_enable;
        m_adc_spi_agent_cfg.coverage_enable = m_base_test_cfg.coverage_enable;
        m_adc_spi_agent_cfg.clk_speed_hz = m_base_test_cfg.spi_clk_frequency;

        m_adc_spi_env_cfg = spi_env_cfg #(adc_regs)::type_id::create("m_adc_spi_env_cfg");
        m_adc_spi_env_cfg.m_spi_agent_cfg = m_adc_spi_agent_cfg;

        // DAC SPI Environment Config
        m_dac_spi_agent_cfg = spi_agent_cfg::type_id::create("m_dac_spi_agent_cfg");
        m_dac_spi_agent_cfg.vif = m_top_cfg.vif_dac_spi;
        m_dac_spi_agent_cfg.is_active = UVM_ACTIVE;
        m_dac_spi_agent_cfg.checks_enable = m_base_test_cfg.checks_enable;
        m_dac_spi_agent_cfg.coverage_enable = m_base_test_cfg.coverage_enable;
        m_dac_spi_agent_cfg.clk_speed_hz = m_base_test_cfg.spi_clk_frequency;

        m_dac_spi_env_cfg = spi_env_cfg #(dac_regs)::type_id::create("m_dac_spi_env_cfg");
        m_dac_spi_env_cfg.m_spi_agent_cfg = m_dac_spi_agent_cfg;

        m_dacp_agent_cfg = dac5311_agent_cfg::type_id::create("m_dacp_agent_cfg");
        m_dacp_agent_cfg.vif = m_top_cfg.vif_dacp;
        m_dacp_agent_cfg.channel = DACP;
        m_dacn_agent_cfg = dac5311_agent_cfg::type_id::create("m_dacn_agent_cfg");
        m_dacn_agent_cfg.vif = m_top_cfg.vif_dacn;
        m_dacn_agent_cfg.channel = DACN;
  
        // Oscillator agent config
        m_clk_agent_cfg = oscillator_agent_cfg::type_id::create("m_clk_agent_cfg");
        m_clk_agent_cfg.vif = m_top_cfg.vif_clk;
        m_clk_agent_cfg.is_active = UVM_ACTIVE;
        m_clk_agent_cfg.checks_enable = m_base_test_cfg.checks_enable;
        m_clk_agent_cfg.coverage_enable = m_base_test_cfg.coverage_enable;
        m_clk_agent_cfg.frequency_threshold = 0.005;
        m_clk_agent_cfg.timeout_time_ns = 50;

        // Reset agent config
        m_reset_agent_cfg = bit_bus_agent_cfg #(.WIDTH(1))::type_id::create("m_reset_agent_cfg");
        m_reset_agent_cfg.vif = m_top_cfg.vif_reset;
        m_reset_agent_cfg.is_active = UVM_ACTIVE;
        m_reset_agent_cfg.checks_enable = m_base_test_cfg.checks_enable;
        m_reset_agent_cfg.coverage_enable = m_base_test_cfg.coverage_enable;

    endfunction

    // Function: build_chip_ral
    // Builds the chip-level RAL once at test scope. Subclasses can override to
    // customize construction while keeping assign_spi_env_rals() unchanged.
    virtual function void build_chip_ral();
        regmodel = chip_top::type_id::create("regmodel", this);
    endfunction

    virtual function void end_of_elaboration_phase(uvm_phase phase);
        // regmodel.build();
        regmodel.ADC = m_adc_spi_env.regmodel;
        regmodel.DAC = m_dac_spi_env.regmodel;
        regmodel.lock_model();
        regmodel.reset();
        
        uvm_top.print_topology();
        uvm_factory::get().print();
        regmodel.print();
    endfunction

    virtual task reset_phase(uvm_phase phase);
        uvm_status_e     status;
        uvm_reg_data_t   value;
        single_value_seq reset_seq;

        // Example usage
        phase.raise_objection(this);
        `uvm_info(get_full_name(), "Starting reset_phase", UVM_LOW);

        fork
            begin
                m_reset_agent.set(0);
                #(m_base_test_cfg.reset_duration * 1e9);
                m_reset_agent.set(1);
                #(m_base_test_cfg.reset_duration * 1e9);
            end
            m_clk_agent.set(1, 125_000_000, 0);
        join

        phase.drop_objection(this);
    endtask

endclass