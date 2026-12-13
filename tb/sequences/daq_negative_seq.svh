class daq_negative_seq extends daq_base_seq;
  `uvm_object_utils(daq_negative_seq)
  function new(string name="daq_negative_seq"); super.new(name); endfunction
  task body();
    raw(0,'h14,0,1);      // hole
    raw(1,'h101,12,1);    // misaligned RAM
    raw(1,'h10,0,1);      // constant version
    raw(1,'h0c,1,1);      // read-clear is not writable
    raw(1,'h40,0,1);      // read-only result
    raw(1,0,'h106,1);     // reserved mode
    raw(1,0,0,1);         // zero divider
    expect_reg(ral.ctrl,'h100);
    wr(ral.ctrl,'h1001);
    raw(1,'h20,99,1);     // gain programming forbidden while busy
    raw(1,0,'h100,1);     // cannot cancel a running conversion
    expect_reg(ral.gain[0],16);
    expect_reg(ral.ctrl,'h1001);
    wait_done();
    wr(ral.ctrl,'h100);
    wr(ral.status_reg,6);
    wr(ral.ctrl,'h101);
    raw(1,0,'h100,1);     // still busy on the fourth and final sampling edge
    expect_reg(ral.status_reg,2);
    expect_reg(ral.version_reg,'h20000);
  endtask
endclass

class daq_collision_seq extends daq_base_seq;
  `uvm_object_utils(daq_collision_seq)
  function new(string name="daq_collision_seq"); super.new(name); endfunction
  task body();
    // With this driver, consecutive completions are four clocks apart.
    // Force overflow only on the last channel, exactly at the W1C edge.
    @(negedge vif.pclk);
    foreach (vif.sample_in[i]) vif.sample_in[i] = (i==3) ? 12'hfff : 12'd0;
    wr(ral.gain[3],32);
    wr(ral.ctrl,'h101);
    wr(ral.status_reg,6);
    expect_reg(ral.status_reg,6); // set wins over W1C
    expect_reg(ral.err_log,8);
    wr(ral.status_reg,6);
    wr(ral.ctrl,'h100);
    wr(ral.ctrl,'h101);
    expect_reg(ral.err_log,0); // RC reads old state on last sampling edge
    expect_reg(ral.err_log,8); // new event survives the clear
    expect_reg(ral.err_log,0);
  endtask
endclass
