class daq_random_test extends daq_base_test;
  `uvm_component_utils(daq_random_test)
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  virtual function daq_base_seq make_scenario();
    daq_random_seq s = daq_random_seq::type_id::create("scenario");
    return s;
  endfunction
endclass
