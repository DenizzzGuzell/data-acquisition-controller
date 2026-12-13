class daq_prediction_seq extends daq_base_seq;
  `uvm_object_utils(daq_prediction_seq)
  function new(string name="daq_prediction_seq"); super.new(name); endfunction
  task body();
    uvm_reg_data_t data;
    ral.ctrl.mode.set(2);
    check_data("pending mode",ral.ctrl.get(),'h104);
    check_data("not yet on APB",ral.ctrl.get_mirrored_value(),'h100);
    rd(ral.ctrl,data);
    check_data("read replaces pending desired",ral.ctrl.get(),'h100);
    // A raw master touches the same physical register, bypassing RAL.
    raw(1,0,'h204);
    check_data("mirror after raw traffic",ral.ctrl.get_mirrored_value(),
               cfg.auto_predict ? 'h100 : 'h204);
    expect_reg(ral.ctrl,'h204);
    check_data("mirror after frontdoor read",ral.ctrl.get_mirrored_value(),'h204);
    // Direct prediction represents a known state. It does not drive a pin.
    if (!ral.ctrl.predict('h600,-1,UVM_PREDICT_DIRECT))
      `uvm_fatal("DIRECT","Direct prediction failed")
    check_data("model only",ral.ctrl.get(),'h600);
    expect_reg(ral.ctrl,'h204);
  endtask
endclass
