class apb_driver extends uvm_driver #(apb_item);
  `uvm_component_utils(apb_driver)
  apb_config cfg;
  virtual apb_if vif;
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(apb_config)::get(this,"","cfg",cfg))
      `uvm_fatal("CFG","Missing driver config")
    vif = cfg.vif;
  endfunction

  task run_phase(uvm_phase phase);
    apb_item tr;
    forever begin
      seq_item_port.get_next_item(tr);
      do @(negedge vif.pclk); while (vif.presetn !== 1'b1);
      vif.psel = 1;
      vif.penable = 0;
      vif.paddr = tr.addr;
      vif.pwrite = tr.write;
      vif.pwdata = tr.wdata;
      @(negedge vif.pclk);
      vif.penable = 1;
      tr.wait_cycles = 0;
      forever begin
        @(posedge vif.pclk);
        if (!vif.presetn) `uvm_fatal("RESET","Reset during transfer is unsupported")
        if (vif.pready === 1'b1) break;
        tr.wait_cycles++;
        if (tr.wait_cycles >= cfg.timeout_cycles)
          `uvm_fatal("APB_TIMEOUT",tr.convert2string())
      end
      tr.rdata = vif.prdata;
      tr.slverr = vif.pslverr;
      // Monitor publication and explicit prediction finish at the
      // preceding posedge. No #0 or arbitrary post-read delay is needed.
      @(negedge vif.pclk);
      vif.psel = 0;
      vif.penable = 0;
      seq_item_port.item_done(); // the request carries the response
    end
  endtask
endclass
