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
