class apb_monitor extends uvm_monitor;
  `uvm_component_utils(apb_monitor)
  uvm_analysis_port #(apb_item) ap, accepted;
  uvm_analysis_port #(daq_cycle) cycles;
  apb_config cfg;
  virtual apb_if vif;
  function new(string name,uvm_component parent);
    super.new(name,parent);
    ap = new("ap",this);
    accepted = new("accepted",this);
    cycles = new("cycles",this);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(apb_config)::get(this,"","cfg",cfg))
      `uvm_fatal("CFG","Missing monitor config")
    vif = cfg.vif;
  endfunction

  task run_phase(uvm_phase phase);
    int unsigned waits;
    daq_cycle c;
    apb_item tr;
    forever begin
      @(posedge vif.pclk);
      c = new("observed");
      c.reset_active = vif.presetn !== 1'b1;
      c.irq = vif.irq;
      foreach (c.pins[i]) c.pins[i] = vif.sample_in[i];
      if (c.reset_active || !vif.penable) waits = 0;
      else if (vif.psel && !vif.pready) waits++;
      else if (vif.psel && vif.pready) begin
        tr = apb_item::type_id::create("observed_transfer");
        tr.addr = vif.paddr;
        tr.write = vif.pwrite;
        tr.wdata = vif.pwdata;
        tr.rdata = vif.prdata;
        tr.slverr = vif.pslverr;
        tr.wait_cycles = waits;
        c.transfer = tr;
        if (cfg.trace) `uvm_info("APB",tr.convert2string(),UVM_LOW)
        ap.write(tr);
        // Rejected transfers must not modify the predictor's model.
        if (tr.slverr === 1'b0) accepted.write(tr);
        waits = 0;
      end
      cycles.write(c);
    end
  endtask
endclass
