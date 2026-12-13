// Two independent top-level sequences, targeting the same word. Because
// each worker writes once, the final value also proves the grant order.
class daq_arbitration_seq extends daq_base_seq;
  `uvm_object_utils(daq_arbitration_seq)
  function new(string name="daq_arbitration_seq"); super.new(name); endfunction
  task body();
    apb_access_seq low, high;
    int unsigned rank, low_rank, high_rank;
    bit strict;
    low = apb_access_seq::type_id::create("early_low");
    high = apb_access_seq::type_id::create("late_high");
    low.address = DAQ_BASE + 'h20;
    high.address = low.address;
    low.wr = 1;
    high.wr = 1;
    low.payload = 11;
    high.payload = 77;
    strict = cfg.bus.arbitration == UVM_SEQ_ARB_STRICT_FIFO;
    if (!strict && cfg.bus.arbitration != UVM_SEQ_ARB_FIFO)
      `uvm_fatal("ARB","This experiment requires FIFO or STRICT_FIFO")
    // Park both requests behind a lock. Priority can only affect grants
    // when the requests are eligible at the same arbitration point.
    lock(bus);
    fork
      begin
        low.start(bus,null,10);
        rank++;
        low_rank = rank;
      end
      begin
        @(negedge vif.pclk);
        high.start(bus,null,200);
        rank++;
        high_rank = rank;
      end
      begin
        repeat (3) @(negedge vif.pclk);
        if (!bus.is_blocked(low) || !bus.is_blocked(high))
          `uvm_error("ARB","Clients escaped staging lock")
        unlock(bus);
      end
    join
    `uvm_info("ORDER",$sformatf("%s low=%0d high=%0d",
              cfg.bus.arbitration.name(),low_rank,high_rank),UVM_LOW)
    if (high_rank != (strict ? 1 : 2) || low_rank != (strict ? 2 : 1))
      `uvm_error("ORDER","Unexpected completion order")
    expect_reg(ral.gain[0],strict ? 11 : 77);
  endtask
endclass
