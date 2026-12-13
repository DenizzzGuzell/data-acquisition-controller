class apb_agent extends uvm_agent;
  `uvm_component_utils(apb_agent)
  apb_config cfg;
  apb_monitor monitor;
  apb_sequencer sequencer;
  apb_driver driver;
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(apb_config)::get(this,"","cfg",cfg))
      `uvm_fatal("CFG","Missing agent config")
    is_active = cfg.activity;
    uvm_config_db#(apb_config)::set(this,"*","cfg",cfg);
    monitor = apb_monitor::type_id::create("monitor",this);
    if (get_is_active() == UVM_ACTIVE) begin
      sequencer = apb_sequencer::type_id::create("sequencer",this);
      driver = apb_driver::type_id::create("driver",this);
    end
  endfunction
  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (get_is_active() == UVM_ACTIVE)
      driver.seq_item_port.connect(sequencer.seq_item_export);
  endfunction
endclass
