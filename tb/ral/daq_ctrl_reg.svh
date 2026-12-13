class daq_ctrl_reg extends uvm_reg;
  `uvm_object_utils(daq_ctrl_reg)
  rand uvm_reg_field enable;
  rand uvm_reg_field mode;
  rand uvm_reg_field sample_div;

  // These are stimulus profiles. RTL only rejects reserved mode and zero divisor.
  constraint profile {
    mode.value inside {[0:2]};
    sample_div.value inside {[1:255]};
    (mode.value == 1) -> sample_div.value >= 64;
    (mode.value == 2) -> sample_div.value <= 16;
  }

  function new(string name="daq_ctrl_reg");
    super.new(name,32,UVM_NO_COVERAGE);
  endfunction

  virtual function void build();
    // parent, width, lsb, access, volatile, reset, has_reset, is_rand, individual
    enable = uvm_reg_field::type_id::create("enable");
    enable.configure(this,1,0,"RW",0,0,1,1,0);
    mode = uvm_reg_field::type_id::create("mode");
    mode.configure(this,2,1,"RW",0,0,1,1,0);
    sample_div = uvm_reg_field::type_id::create("sample_div");
    sample_div.configure(this,8,8,"RW",0,1,1,1,0);
  endfunction
endclass
