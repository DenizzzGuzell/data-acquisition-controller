class daq_strict_test extends daq_base_test;
  `uvm_component_utils(daq_strict_test)
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  virtual function void configure_test();
    cfg.bus.arbitration = UVM_SEQ_ARB_STRICT_FIFO;
  endfunction
  virtual function daq_base_seq make_scenario();
    daq_arbitration_seq s = daq_arbitration_seq::type_id::create("scenario");
    return s;
  endfunction
endclass
