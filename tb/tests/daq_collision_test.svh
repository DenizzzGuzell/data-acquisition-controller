class daq_collision_test extends daq_base_test;
  `uvm_component_utils(daq_collision_test)
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  virtual function daq_base_seq make_scenario();
    daq_collision_seq s = daq_collision_seq::type_id::create("scenario");
    return s;
  endfunction
endclass
