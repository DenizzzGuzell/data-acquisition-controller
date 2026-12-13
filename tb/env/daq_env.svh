// Virtual sequences coordinate the bus, register model and input pins.
// They have no dedicated driver.
class daq_virtual_sequencer extends uvm_sequencer #(uvm_sequence_item);
  `uvm_component_utils(daq_virtual_sequencer)
  uvm_analysis_port #(daq_preload_t) preload_ap;
  apb_sequencer bus;
  daq_reg_block ral;
  daq_config cfg;
  function new(string name,uvm_component parent); super.new(name,parent);
    preload_ap = new("preload_ap",this);
  endfunction
endclass

class daq_env extends uvm_env;
  `uvm_component_utils(daq_env)
  daq_config cfg;
  apb_agent agent;
  daq_virtual_sequencer vsqr;
  daq_reg_block ral;
  daq_apb_adapter adapter;
  uvm_reg_predictor #(apb_item) predictor;
  daq_done_callback done_cb;
  daq_scoreboard scoreboard;
  daq_coverage cov;

  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(daq_config)::get(this,"","cfg",cfg))
      `uvm_fatal("CFG","Missing environment config")
    cfg.validate();
    uvm_config_db#(apb_config)::set(this,"agent","cfg",cfg.bus);
    uvm_config_db#(daq_check_config)::set(this,"scoreboard","cfg",cfg.checks);
    agent = apb_agent::type_id::create("agent",this);
    vsqr = daq_virtual_sequencer::type_id::create("vsqr",this);
    ral = daq_reg_block::type_id::create("ral");
    ral.build();
    done_cb = daq_done_callback::type_id::create("done_cb");
    uvm_reg_field_cb::add(ral.status_reg.done,done_cb);
    adapter = daq_apb_adapter::type_id::create("adapter");
    if (!cfg.auto_predict)
      predictor = uvm_reg_predictor#(apb_item)::type_id::create("predictor",this);
    if (cfg.checks.scoreboard)
      scoreboard = daq_scoreboard::type_id::create("scoreboard",this);
    if (cfg.checks.coverage) cov = daq_coverage::type_id::create("cov",this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    vsqr.cfg = cfg;
    vsqr.ral = ral;
    vsqr.bus = agent.sequencer;
    if (cfg.bus.activity == UVM_ACTIVE)
      ral.apb_map.set_sequencer(agent.sequencer,adapter);
    ral.apb_map.set_auto_predict(cfg.auto_predict);
    ral.apb_map.set_check_on_read(0);
    if (!cfg.auto_predict) begin
      predictor.map = ral.apb_map;
      predictor.adapter = adapter;
      agent.monitor.accepted.connect(predictor.bus_in);
    end
    if (scoreboard != null) begin
      agent.monitor.cycles.connect(scoreboard.analysis_export);
      vsqr.preload_ap.connect(scoreboard.preload_in);
    end
    if (cov != null) agent.monitor.ap.connect(cov.analysis_export);
  endfunction
endclass
