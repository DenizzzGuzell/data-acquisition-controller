class apb_config extends uvm_object;
  `uvm_object_utils(apb_config)
  virtual apb_if vif;
  uvm_active_passive_enum activity = UVM_ACTIVE;
  uvm_sequencer_arb_mode arbitration = UVM_SEQ_ARB_STRICT_FIFO;
  int unsigned timeout_cycles = 12;
  bit trace;
  function new(string name="apb_config"); super.new(name); endfunction
endclass
