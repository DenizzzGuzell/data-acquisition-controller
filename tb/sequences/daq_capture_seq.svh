class daq_capture_base_seq extends daq_base_seq;
  `uvm_object_utils(daq_capture_base_seq)
  function new(string name="daq_capture_base_seq"); super.new(name); endfunction

  task scan(int unsigned setup_word = 'h100);
    wr(ral.ctrl,setup_word & 'hff06); // force a fresh rising edge
    wr(ral.status_reg,6);
    wr(ral.ctrl,setup_word | 1);
    wait_done();
  endtask
  task expect_irq(bit wanted);
    if (vif.irq !== wanted)
      `uvm_error("IRQ",$sformatf("expected=%b actual=%b",wanted,vif.irq))
  endtask
  task expect_record(int unsigned tag_id, int unsigned ch, int unsigned value,
                     bit sat = 0);
    bit [31:0] word = {tag_id[7:0],5'b0,sat,ch[1:0],value[15:0]};
    expect_reg(ral.head_data,word);
    expect_reg(ral.pop_data,word);
  endtask
endclass

class daq_capture_seq extends daq_capture_base_seq;
  `uvm_object_utils(daq_capture_seq)
  function new(string name="daq_capture_seq"); super.new(name); endfunction
  task body();
    // Drive exact-limit and clipped products with identical 16-bit data.
    @(negedge vif.pclk);
    vif.sample_in[2] = 257;
    vif.sample_in[3] = 258;
    wr(ral.gain[0],0);
    wr(ral.gain[2],255);
    wr(ral.gain[3],255);
    wr(ral.cap_cfg,'hf47);
    scan();
    expect_reg(ral.cap_status,'h14);
    expect_irq(1);
    expect_reg(ral.head_data,0);
    expect_record(0,0,0);
    expect_irq(0);
    expect_record(0,1,32);
    expect_record(0,2,65535,0);
    expect_record(0,3,65535,1);
    expect_reg(ral.err_log,8);
    expect_reg(ral.head_data,0);
    raw(0,'h58,0,1);
    // Sparse capture changes only the record stream. All results advance.
    wr(ral.cap_cfg,'ha13);
    vif.sample_in[2] = 1;
    scan();
    expect_reg(ral.result_reg[2],255);
    expect_reg(ral.cap_status,'h12);
    // Disable recording and leave the level interrupt armed.
    wr(ral.cap_cfg,'ha12);
    scan();
    expect_irq(1);
    expect_record(1,1,32);
    expect_record(1,3,65535,1);
    expect_irq(0);
    expect_reg(ral.scan_count,3);
    expect_reg(ral.drop_count,0);
    // Close the clipped side of the entire channel x saturation cross.
    wr(ral.cap_cfg,'hf41);
    foreach (ral.gain[i]) begin
      wr(ral.gain[i],255);
      vif.sample_in[i] = 4095;
    end
    scan();
    for (int i=0; i<4; i++) expect_record(3,i,65535,1);
  endtask
endclass

class daq_exchange_seq extends daq_capture_base_seq;
  `uvm_object_utils(daq_exchange_seq)
  function new(string name="daq_exchange_seq"); super.new(name); endfunction
  task body();
    wr(ral.cap_cfg,'hf85); // only overrun can raise IRQ
    scan();
    scan();
    expect_reg(ral.cap_status,'h18);
    expect_irq(0);
    // The driver completes transfers four clocks apart. Put channel 0 on
    // the exact pop edge and suppress channels 1..3 in the FIFO.
    wr(ral.cap_cfg,'h185);
    wr(ral.ctrl,'h400);
    wr(ral.ctrl,'h401);
    expect_reg(ral.pop_data,16); // tag 0, channel 0
    wait_done();
    expect_reg(ral.cap_status,'h18);
    expect_reg(ral.drop_count,0);
    wr(ral.ctrl,'h400);
    wr(ral.ctrl,'h401);
    wr(ral.cap_status,32); // W1C collides with a drop
    wait_done();
    expect_reg(ral.cap_status,'h38);
    expect_irq(1);
    expect_reg(ral.drop_count,1);
    wr(ral.cap_cfg,'hf85);
    scan(); // four more losses, oldest records survive
    expect_reg(ral.drop_count,5);
    for (int i=1; i<8; i++) expect_record(i/4,i%4,16*(i%4+1));
    expect_record(2,0,16);
    expect_reg(ral.cap_status,32);
    expect_irq(1);
    wr(ral.cap_status,32);
    expect_irq(0);
    // Empty pop is rejected before the coincident push. No bypass path.
    wr(ral.cap_cfg,'h111);
    wr(ral.ctrl,'h400);
    wr(ral.ctrl,'h401);
    raw(0,'h58,0,1);
    wait_done();
    expect_record(5,0,16);
    expect_reg(ral.scan_count,6);
  endtask
endclass

class daq_protection_seq extends daq_capture_base_seq;
  `uvm_object_utils(daq_protection_seq)
  function new(string name="daq_protection_seq"); super.new(name); endfunction
  task body();
    raw(1,'h50,'hf01,1);
    raw(1,'h50,'hf91,1);
    raw(1,'h58,1,1);
    raw(1,'h5c,1,1);
    raw(1,'h60,1,1);
    raw(0,'h64,0,1);
    raw(1,'h68,1,1);
    expect_reg(ral.cap_cfg,'hf40);
    raw(1,'h50,'hffff_ff4f);
    expect_reg(ral.cap_cfg,'hf47);
    wr(ral.ctrl,'h801);
    raw(1,'h50,'h410,1);
    raw(1,'h64,1,1);
    wait_done();
    scan();
    scan();
    wr(ral.command,0);
    expect_reg(ral.cap_status,'h38);
    wr(ral.command,1);
    expect_reg(ral.cap_status,32);
    expect_reg(ral.head_data,0);
    expect_reg(ral.drop_count,4);
    expect_reg(ral.scan_count,3);
    expect_irq(1);
    wr(ral.cap_status,32);
    expect_irq(0);
    wr(ral.cap_cfg,'h011); // enabled, empty channel mask
    scan();
    expect_reg(ral.cap_status,0);
  endtask
endclass

class daq_rollover_seq extends daq_capture_base_seq;
  `uvm_object_utils(daq_rollover_seq)
  function new(string name="daq_rollover_seq"); super.new(name); endfunction
  task body();
    // Let disabled scans advance time before crossing the 8-bit tag boundary.
    repeat (254) scan();
    wr(ral.cap_cfg,'h811);
    for (int i=254; i<=257; i++) begin
      scan();
      expect_record(i,3,64);
    end
    expect_reg(ral.scan_count,258);
    expect_reg(ral.drop_count,0);
  endtask
endclass
