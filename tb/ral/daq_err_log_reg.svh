class daq_err_log_reg extends uvm_reg;
  `uvm_object_utils(daq_err_log_reg)
  uvm_reg_field error_code;

  function new(string name="daq_err_log_reg");
    super.new(name,32,UVM_NO_COVERAGE);
  endfunction

  virtual function void build();
    // parent, width, lsb, access, volatile, reset, has_reset, is_rand, individual
    error_code = uvm_reg_field::type_id::create("error_code");
    error_code.configure(this,8,0,"RC",1,0,1,0,0);
    error_code.set_compare(UVM_NO_CHECK); // checked by the cycle model
  endfunction
endclass
