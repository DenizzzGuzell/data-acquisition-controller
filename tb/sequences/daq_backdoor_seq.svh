class daq_backdoor_seq extends daq_base_seq;
  `uvm_object_utils(daq_backdoor_seq)
  function new(string name="daq_backdoor_seq"); super.new(name); endfunction
  task body();
    uvm_status_e st;
    uvm_reg_data_t data;
    // Generate an error through normal pin activity. A backdoor injection
    // into ERR_LOG would require notifying the independent reference model.
    @(negedge vif.pclk);
    foreach (vif.sample_in[i]) vif.sample_in[i] = 12'hfff;
    wr(ral.gain[0],32);
    wr(ral.ctrl,'h201);
    wait_done();
    ral.err_log.peek(st,data);
    require_ok(st,"peek before RC");
    check_data("peek preserves error",data,1);
    expect_reg(ral.err_log,1);
    ral.err_log.peek(st,data);
    require_ok(st,"peek after RC");
    check_data("cleared",data,0);
    // Deposit and restore between transfers. Do not leave the checker
    // unaware of a lasting state change or alter gain during acquisition.
    ral.gain[0].poke(st,77);
    require_ok(st,"poke gain");
    ral.gain[0].peek(st,data);
    require_ok(st,"peek gain");
    check_data("deposited gain",data,77);
    ral.gain[0].poke(st,32);
    require_ok(st,"restore gain");
    expect_reg(ral.gain[0],32);
  endtask
endclass

class daq_counter_boundary_seq extends daq_capture_base_seq;
  `uvm_object_utils(daq_counter_boundary_seq)
  function new(string name="daq_counter_boundary_seq"); super.new(name); endfunction
  task body();
    uvm_status_e st;
    daq_preload_t seed_values;
    // Skip billions of cycles. Deliver the intended stimulus independently
    // to the reference model. Frontdoor reads verify the actual deposits.
    seed_values = '{32'hffff_fffe,32'hffff_fffe};
    @(negedge vif.pclk);
    ral.scan_count.poke(st,seed_values.scans);
    require_ok(st,"preload SCAN_COUNT");
    ral.drop_count.poke(st,seed_values.drops);
    require_ok(st,"preload DROP_COUNT");
    p_sequencer.preload_ap.write(seed_values);
    expect_reg(ral.scan_count,'hffff_fffe);
    expect_reg(ral.drop_count,'hffff_fffe);
    wr(ral.cap_cfg,'hf81);
    scan();
    expect_reg(ral.scan_count,'hffff_ffff);
    scan();
    expect_reg(ral.scan_count,0);
    scan(); // four drops take a counter one below its limit to saturation
    expect_reg(ral.drop_count,'hffff_ffff);
    expect_reg(ral.scan_count,1);
    expect_record(254,0,16);
    wr(ral.command,1);
    expect_reg(ral.drop_count,'hffff_ffff);
  endtask
endclass
