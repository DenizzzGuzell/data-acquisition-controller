class daq_status_reg extends uvm_reg;
  `uvm_object_utils(daq_status_reg)
  uvm_reg_field busy;
  uvm_reg_field done;
  uvm_reg_field overflow;

  function new(string name="daq_status_reg");
    super.new(name,32,UVM_NO_COVERAGE);
  endfunction

  virtual function void build();
    // parent, width, lsb, access, volatile, reset, has_reset, is_rand, individual
    busy = uvm_reg_field::type_id::create("busy");
    busy.configure(this,1,0,"RO",1,0,1,0,0);
    busy.set_compare(UVM_NO_CHECK); // checked by the cycle model
    done = uvm_reg_field::type_id::create("done");
    done.configure(this,1,1,"W1C",1,0,1,0,0);
    done.set_compare(UVM_NO_CHECK); // checked by the cycle model
    overflow = uvm_reg_field::type_id::create("overflow");
    overflow.configure(this,1,2,"W1C",1,0,1,0,0);
    overflow.set_compare(UVM_NO_CHECK); // checked by the cycle model
  endfunction
endclass
