class daq_check_config extends uvm_object;
  `uvm_object_utils(daq_check_config)
  bit scoreboard = 1;
  bit coverage = 1;
  bit check_irq = 1;
  int unsigned expected_waits = 1;
  function new(string name="daq_check_config"); super.new(name); endfunction
endclass

class daq_config extends uvm_object;
  `uvm_object_utils(daq_config)
  apb_config bus;
  daq_check_config checks;
  bit auto_predict;
  int unsigned iterations = 12;
  int unsigned poll_limit = 550;
  function new(string name="daq_config");
    super.new(name);
    bus = apb_config::type_id::create("bus");
    checks = daq_check_config::type_id::create("checks");
  endfunction
  function void validate();
    if (bus.vif == null || bus.timeout_cycles < 2 || iterations == 0 || poll_limit == 0)
      `uvm_fatal("CFG","Invalid interface, timeout or loop count")
    if (auto_predict && bus.activity == UVM_PASSIVE)
      `uvm_fatal("CFG","A passive agent needs explicit prediction")
  endfunction
endclass
