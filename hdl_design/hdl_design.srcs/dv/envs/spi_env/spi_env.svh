/**
Class: spi_env

SPI monitor, burst splitter, and register model.

SPI monitor -> packet splitter -> spi_reg_predictor -> uvm_reg_predictor
The same spi_reg_predictor port feeds every other listener.
*/
class spi_env #(
    type REGBLOCK = uvm_reg_block
) extends uvm_env;

    `uvm_component_param_utils(spi_env #(REGBLOCK))

    reg2spi_adapter                 m_adapter;
    spi_agent                       m_spi_agent;
    spi_packet_splitter             m_packet_splitter;
    spi_reg_predictor               m_spi_reg_predictor;
    uvm_reg_predictor #(spi_packet) m_reg_predictor;
    REGBLOCK                        regmodel;

    function new(string name = "spi_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    virtual function void build_phase(uvm_phase phase);
        spi_env_cfg #(REGBLOCK) cfg;

        super.build_phase(phase);

        // Get config object
        if (!uvm_config_db #(spi_env_cfg #(REGBLOCK))::get(this, "", "cfg", cfg)) begin
            `uvm_fatal(get_full_name(), "Could not get spi_env_cfg from config_db");
        end

        if (!cfg.has_external_ral()) begin
            `uvm_info(
                get_full_name(),
                "No RAL specified in config, building new register block",
                UVM_LOW
            )
            regmodel = REGBLOCK::type_id::create($sformatf("regmodel_%s", get_full_name()), this);
            regmodel.build();
            regmodel.lock_model();
            regmodel.reset();
        end
        else begin
            `uvm_info(
                get_full_name(),
                $sformatf(
                    "External RAL is supplied in spi_env_cfg; %0s will use a pointer to that instance.",
                    get_full_name()
                ),
                UVM_LOW
            );
            regmodel = cfg.regmodel;
        end
        uvm_config_db #(uvm_reg_block)::set(
            this, "m_spi_reg_predictor", "m_ral", regmodel);

        // Set spi_agent_cfg into config_db for spi_agent
        uvm_config_db #(spi_agent_cfg)::set(this, "m_spi_agent", "cfg", cfg.m_spi_agent_cfg);
        m_spi_agent = spi_agent::type_id::create("m_spi_agent", this);
        m_packet_splitter = spi_packet_splitter::type_id::create("m_packet_splitter", this);
        m_spi_reg_predictor = spi_reg_predictor::type_id::create("m_spi_reg_predictor", this);
        m_reg_predictor = uvm_reg_predictor #(spi_packet)::type_id::create("m_reg_predictor", this); 
        m_adapter = reg2spi_adapter::type_id::create("adapter", this);
        
    endfunction : build_phase

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);

        // connect register chain
        m_spi_agent.monitor.mon_analysis_port.connect(m_packet_splitter.analysis_export);
        m_packet_splitter.ap.connect(m_spi_reg_predictor.analysis_export);
        m_spi_reg_predictor.ap.connect(m_reg_predictor.bus_in);
        m_reg_predictor.map = regmodel.default_map;
        m_reg_predictor.adapter = m_adapter;

        regmodel.default_map.set_sequencer(m_spi_agent.sequencer, m_adapter);
        regmodel.default_map.set_auto_predict(1);
        `uvm_info(
            get_full_name(),
            $sformatf("%s", m_spi_agent.sequencer.sprint()),
            UVM_LOW
        )
    endfunction : connect_phase

endclass : spi_env
