class daq_irq_en_reg extends uvm_reg;
  `uvm_object_utils(daq_irq_en_reg)
  rand uvm_reg_field done_en;
  rand uvm_reg_field overflow_en;

  function new(string name="daq_irq_en_reg");
    super.new(name,32,UVM_NO_COVERAGE);
  endfunction

  virtual function void build();
    // parent, width, lsb, access, volatile, reset, has_reset, is_rand, individual
    done_en = uvm_reg_field::type_id::create("done_en");
    done_en.configure(this,1,0,"RW",0,0,1,1,0);
    overflow_en = uvm_reg_field::type_id::create("overflow_en");
    overflow_en.configure(this,1,1,"RW",0,0,1,1,0);
  endfunction
endclass
