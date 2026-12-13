class daq_functional_seq extends daq_base_seq;
  `uvm_object_utils(daq_functional_seq)
  function new(string name="daq_functional_seq"); super.new(name); endfunction
  task body();
    uvm_reg_data_t data;
    uvm_status_e st;
    // Deliberately saturate channel 3. Other channels stay in range.
    @(negedge vif.pclk);
    foreach (vif.sample_in[i]) vif.sample_in[i] = (i == 3) ? 12'd4095 : 12'(i+1);
    foreach (ral.gain[i]) wr(ral.gain[i],(i+1)*10);
    ral.irq_en.done_en.set(1);
    ral.irq_en.overflow_en.set(1);
    flush_reg(ral.irq_en);
    ral.ctrl.mode.set(2);
    ral.ctrl.sample_div.set(8);
    ral.ctrl.enable.set(1);
    check_data("desired",ral.ctrl.get(),'h805);
    check_data("before update",ral.ctrl.get_mirrored_value(),'h100);
    flush_reg(ral.ctrl);
    check_data("after update",ral.ctrl.get_mirrored_value(),'h805);
    expect_reg(ral.ctrl,'h805);
    wait_done();
    expect_reg(ral.status_reg,6);
    if (vif.irq !== 1) `uvm_error("IRQ","Missing interrupt")
    foreach (ral.result_reg[i])
      expect_reg(ral.result_reg[i],i == 3 ? 65535 : (i+1)*(i+1)*10);
    wr(ral.status_reg,2); // W1C only DONE, leave OVERFLOW pending
    expect_reg(ral.status_reg,4);
    if (vif.irq !== 1) `uvm_error("IRQ","Overflow must hold IRQ high")
    expect_reg(ral.err_log,8); // value returned before RC takes effect
    check_data("RC prediction",ral.err_log.get_mirrored_value(),0);
    expect_reg(ral.err_log,0);
    wr(ral.status_reg,4);
    expect_reg(ral.status_reg,0);
    if (vif.irq !== 0) `uvm_error("IRQ","Stale IRQ")
    wr(ral.ctrl,'h804);
    for (int i=0; i<64; i++) begin
      ral.scratch_mem.write(st,i,32'h5a00_0000+i,UVM_FRONTDOOR,ral.apb_map,this);
      require_ok(st,"RAM write");
    end
    for (int i=63; i>=0; i--) begin
      ral.scratch_mem.read(st,i,data,UVM_FRONTDOOR,ral.apb_map,this);
      require_ok(st,"RAM read");
      check_data("RAM",data,32'h5a00_0000+i);
    end
  endtask
endclass
