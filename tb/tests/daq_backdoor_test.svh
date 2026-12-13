class daq_backdoor_test extends daq_base_test;
  `uvm_component_utils(daq_backdoor_test)
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  virtual function daq_base_seq make_scenario();
    daq_backdoor_seq s = daq_backdoor_seq::type_id::create("scenario");
    return s;
  endfunction
endclass
