// Deterministic coverage closure for mode/divider combinations that the
// constrained-random production profile deliberately excludes.
class daq_timing_seq extends daq_capture_base_seq;
  `uvm_object_utils(daq_timing_seq)
  function new(string name="daq_timing_seq"); super.new(name); endfunction
  task body();
    int unsigned divisors[5] = '{1,3,17,64,255};
    int unsigned word, count;
    for (int m=0; m<3; m++) begin
      foreach (divisors[i]) begin
        word = (divisors[i] << 8) | (m << 1);
        scan(word);
        count++;
        expect_reg(ral.scan_count,count);
        wr(ral.ctrl,word | 1); // no ENABLE edge, no second scan
        expect_reg(ral.status_reg,2);
        expect_reg(ral.scan_count,count);
      end
    end
    expect_reg(ral.cap_status,0);
  endtask
endclass

class daq_live_reset_seq extends daq_capture_base_seq;
  `uvm_object_utils(daq_live_reset_seq)
  function new(string name="daq_live_reset_seq"); super.new(name); endfunction
  task body();
    daq_reset_seq restart = daq_reset_seq::type_id::create("restart");
    wr(ral.cap_cfg,'hf13);
    wr(ral.ctrl,'h801);
    // Drive a change between samples 0 and 1. A snapshot at start would
    // give 32 for channel 1. Sampling all inputs at the end would give 1600 for 0.
    repeat (9) @(negedge vif.pclk);
    foreach (vif.sample_in[i]) vif.sample_in[i] = 12'(100+i);
    wait_done();
    expect_record(0,0,16);
    for (int i=1; i<4; i++) expect_record(0,i,16*(100+i));
    wr(ral.ctrl,'h1000);
    wr(ral.ctrl,'h1001);
    repeat (18) @(negedge vif.pclk);
    expect_irq(1);
    // Reset an active acquisition between bus transfers. Channel 0 has
    // committed. Channels 1..3 must never complete this abandoned scan.
    restart.start(p_sequencer,this);
    expect_irq(0);
    scan();
    expect_reg(ral.scan_count,1);
    expect_reg(ral.result_reg[3],1648);
  endtask
endclass

class daq_stream_stress_seq extends daq_capture_base_seq;
  `uvm_object_utils(daq_stream_stress_seq)
  function new(string name="daq_stream_stress_seq"); super.new(name); endfunction
  task body();
    uvm_reg_data_t state, data;
    int unsigned n;
    repeat (cfg.iterations) begin
      if (!ral.cap_cfg.randomize() with { enable.value == 1; })
        `uvm_fatal("RAND","Capture policy randomization failed")
      flush_reg(ral.cap_cfg);
      @(negedge vif.pclk);
      foreach (vif.sample_in[i]) vif.sample_in[i] = 12'($urandom_range(4095,0));
      foreach (ral.gain[i]) wr(ral.gain[i],$urandom_range(255,0));
      scan($urandom_range(12,1) << 8);
      rd(ral.cap_status,state);
      n = $urandom_range(int'(state[3:0]),0);
      repeat (n) rd(ral.pop_data,data);
      if ($urandom_range(1,0)) wr(ral.cap_status,32);
      if ($urandom_range(7,0) == 0) wr(ral.command,1);
      rd(ral.drop_count,data);
      rd(ral.err_log,data);
    end
    rd(ral.cap_status,state);
    repeat (state[3:0]) rd(ral.pop_data,data);
    expect_reg(ral.head_data,0);
    expect_reg(ral.scan_count,cfg.iterations);
  endtask
endclass

// A background DMA-like software client uses the same APB sequencer.
// It is independent of the locked service routine and has no RAL parent.
class daq_service_seq extends daq_capture_base_seq;
  `uvm_object_utils(daq_service_seq)
  function new(string name="daq_service_seq"); super.new(name); endfunction
  task body();
    apb_access_seq writer = apb_access_seq::type_id::create("writer");
    bit completed;
    wr(ral.cap_cfg,'hf43);
    scan();
    expect_irq(1);
    writer.wr = 1;
    writer.address = DAQ_BASE + 'h100;
    writer.payload = 'h1234_abcd;
    lock(bus);
    fork
      begin
        writer.start(bus,null,250);
        completed = 1;
      end
      begin
        expect_reg(ral.cap_status,'h14);
        if (!bus.is_blocked(writer)) `uvm_error("SERVICE","Writer escaped lock")
        for (int i=0; i<4; i++) expect_record(0,i,16*(i+1));
        expect_irq(0);
        if (completed) `uvm_error("SERVICE","Unexpected interleaving")
        unlock(bus);
      end
    join
    raw(0,'h100,0); // scoreboard checks the other client's data
    expect_reg(ral.cap_status,0);
  endtask
endclass
