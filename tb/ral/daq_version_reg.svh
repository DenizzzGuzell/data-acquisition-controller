class daq_version_reg extends uvm_reg;
  `uvm_object_utils(daq_version_reg)
  uvm_reg_field major;
  uvm_reg_field minor;
  uvm_reg_field patch;

  function new(string name="daq_version_reg");
    super.new(name,32,UVM_NO_COVERAGE);
  endfunction

  virtual function void build();
    // parent, width, lsb, access, volatile, reset, has_reset, is_rand, individual
    major = uvm_reg_field::type_id::create("major");
    major.configure(this,8,16,"RO",0,1,1,0,0);
    minor = uvm_reg_field::type_id::create("minor");
    minor.configure(this,8,8,"RO",0,2,1,0,0);
    patch = uvm_reg_field::type_id::create("patch");
    patch.configure(this,8,0,"RO",0,3,1,0,0);
  endfunction
endclass
