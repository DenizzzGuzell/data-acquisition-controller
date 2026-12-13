class apb_sequencer extends uvm_sequencer #(apb_item);
  `uvm_component_utils(apb_sequencer)
  apb_config cfg;
  function new(string name, uvm_component parent); super.new(name,parent); endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(apb_config)::get(this,"","cfg",cfg))
      `uvm_fatal("CFG","Missing sequencer config")
    set_arbitration(cfg.arbitration);
  endfunction
endclass
