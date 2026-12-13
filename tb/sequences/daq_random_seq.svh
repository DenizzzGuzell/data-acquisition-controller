class daq_random_seq extends daq_base_seq;
  `uvm_object_utils(daq_random_seq)
  function new(string name="daq_random_seq"); super.new(name); endfunction
  task body();
    uvm_reg_data_t expected_ctrl, errors_read;
    repeat (cfg.iterations) begin
      @(negedge vif.pclk);
      foreach (vif.sample_in[i]) vif.sample_in[i] = 12'($urandom_range(4095,0));
      foreach (ral.gain[i]) begin
        if (!ral.gain[i].randomize()) `uvm_fatal("RAND","Gain randomization failed")
        flush_reg(ral.gain[i]);
      end
      if (!ral.irq_en.randomize()) `uvm_fatal("RAND","IRQ randomization failed")
      flush_reg(ral.irq_en);
      if (!ral.ctrl.randomize() with { enable.value == 1; })
        `uvm_fatal("RAND","CTRL randomization failed")
      expected_ctrl = ral.ctrl.get(); // save before the read updates both copies
      flush_reg(ral.ctrl);
      expect_reg(ral.ctrl,expected_ctrl);
      wait_done();
      foreach (ral.result_reg[i]) rd(ral.result_reg[i],errors_read);
      rd(ral.err_log,errors_read);
      expect_reg(ral.err_log,0);
      wr(ral.status_reg,6);
      wr(ral.ctrl,expected_ctrl & 'hff06); // rearm the rising edge
    end
  endtask
endclass
