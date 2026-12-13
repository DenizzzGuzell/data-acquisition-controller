class daq_reset_seq extends daq_base_seq;
  `uvm_object_utils(daq_reset_seq)
  function new(string name="daq_reset_seq"); super.new(name); endfunction
  task body();
    uvm_status_e st;
    uvm_reg regs[$];
    // Quiesce all masters first. This example resets only between transfers.
    vif.reset_bus();
    ral.reset("HARD");
    ral.get_registers(regs);
    foreach (regs[i]) begin
      if (regs[i] == ral.err_log || regs[i] == ral.status_reg ||
          regs[i] == ral.pop_data || regs[i] == ral.command) continue;
      regs[i].mirror(st,UVM_CHECK,UVM_FRONTDOOR,ral.apb_map,this);
      require_ok(st,regs[i].get_name());
    end
    // Explicit expectations for volatile fields excluded from do_check.
    expect_reg(ral.cap_cfg,'hf40);
    expect_reg(ral.cap_status,0);
    expect_reg(ral.head_data,0);
    expect_reg(ral.scan_count,0);
    expect_reg(ral.drop_count,0);
    expect_reg(ral.status_reg,0);
    expect_reg(ral.err_log,0);
    foreach (ral.result_reg[i]) expect_reg(ral.result_reg[i],0);
    expect_reg(ral.version_reg,'h20000);
  endtask
endclass

class daq_warm_reset_seq extends daq_base_seq;
  `uvm_object_utils(daq_warm_reset_seq)
  function new(string name="daq_warm_reset_seq"); super.new(name); endfunction
  task body();
    daq_reset_seq reset_seq = daq_reset_seq::type_id::create("again");
    uvm_status_e st;
    uvm_reg_data_t data;
    wr(ral.gain[2],91);
    wr(ral.irq_en,3);
    ral.scratch_mem.write(st,5,'hdead_beef,UVM_FRONTDOOR,ral.apb_map,this);
    require_ok(st,"RAM initialization");
    wr(ral.ctrl,'h801);
    wait_done();
    reset_seq.start(p_sequencer,this);
    expect_reg(ral.gain[2],16);
    ral.scratch_mem.read(st,5,data,UVM_FRONTDOOR,ral.apb_map,this);
    require_ok(st,"RAM retention");
    check_data("RAM across reset",data,'hdead_beef);
  endtask
endclass
