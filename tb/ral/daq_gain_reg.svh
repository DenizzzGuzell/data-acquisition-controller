class daq_gain_reg extends uvm_reg;
  `uvm_object_utils(daq_gain_reg)
  rand uvm_reg_field gain_value;

  constraint useful_gain { gain_value.value inside {[1:200]}; }

  function new(string name="daq_gain_reg");
    super.new(name,32,UVM_NO_COVERAGE);
  endfunction

  virtual function void build();
    // parent, width, lsb, access, volatile, reset, has_reset, is_rand, individual
    gain_value = uvm_reg_field::type_id::create("gain_value");
    gain_value.configure(this,8,0,"RW",0,16,1,1,0);
  endfunction
endclass
