class daq_lock_test extends daq_base_test;
  `uvm_component_utils(daq_lock_test)
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  virtual function daq_base_seq make_scenario();
    daq_lock_example_seq s = daq_lock_example_seq::type_id::create("scenario");
    return s;
  endfunction
endclass
