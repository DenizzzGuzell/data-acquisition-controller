class daq_base_test extends uvm_test;
  `uvm_component_utils(daq_base_test)
  daq_env env;
  daq_config cfg;
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  virtual function void configure_test();
    // Derived tests set policy before the environment starts building.
  endfunction
  virtual function daq_base_seq make_scenario();
    daq_functional_seq s = daq_functional_seq::type_id::create("scenario");
    return s;
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg = daq_config::type_id::create("cfg");
    if (!uvm_config_db#(virtual apb_if)::get(this,"","vif",cfg.bus.vif))
      `uvm_fatal("CFG","No APB interface at uvm_test_top")
    cfg.bus.trace = $test$plusargs("DAQ_TRACE");
    cfg.checks.coverage = !$test$plusargs("DAQ_NO_COV");
    void'($value$plusargs("DAQ_ITERS=%d",cfg.iterations));
    configure_test();
    cfg.validate();
    uvm_config_db#(daq_config)::set(this,"env","cfg",cfg);
    env = daq_env::type_id::create("env",this);
  endfunction

  task run_phase(uvm_phase phase);
    daq_reset_seq reset_seq;
    daq_base_seq scenario;
    phase.raise_objection(this);
    `uvm_info("CONFIG",$sformatf("arb=%s auto_predict=%0b iterations=%0d",
      cfg.bus.arbitration.name(),cfg.auto_predict,cfg.iterations),UVM_LOW)
    reset_seq = daq_reset_seq::type_id::create("reset_seq");
    reset_seq.start(env.vsqr);
    scenario = make_scenario();
    scenario.start(env.vsqr);
    repeat (2) @(posedge cfg.bus.vif.pclk);
    `uvm_info("DAQ_END",$sformatf("%s completed",get_type_name()),UVM_NONE)
    phase.drop_objection(this);
  endtask
endclass
