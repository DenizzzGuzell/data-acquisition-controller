class daq_result_reg extends uvm_reg;
  `uvm_object_utils(daq_result_reg)
  uvm_reg_field sample_value;

  function new(string name="daq_result_reg");
    super.new(name,32,UVM_NO_COVERAGE);
  endfunction

  virtual function void build();
    // parent, width, lsb, access, volatile, reset, has_reset, is_rand, individual
    sample_value = uvm_reg_field::type_id::create("sample_value");
    sample_value.configure(this,16,0,"RO",1,0,1,0,0);
    sample_value.set_compare(UVM_NO_CHECK); // checked by the cycle model
  endfunction
endclass
