// A child can use the physical sequencer while its ancestor owns the lock.
class daq_locked_child_seq extends daq_base_seq;
  `uvm_object_utils(daq_locked_child_seq)
  function new(string name="daq_locked_child_seq"); super.new(name); endfunction
  task body();
    wr(ral.gain[1],42);
    expect_reg(ral.gain[1],42);
  endtask
endclass

class daq_lock_example_seq extends daq_base_seq;
  `uvm_object_utils(daq_lock_example_seq)
  function new(string name="daq_lock_example_seq"); super.new(name); endfunction
  task body();
    daq_locked_child_seq child;
    apb_access_seq rival;
    bit rival_finished;
    child = daq_locked_child_seq::type_id::create("child");
    rival = apb_access_seq::type_id::create("rival");
    rival.address = DAQ_BASE + 'h24;
    rival.wr = 1;
    rival.payload = 99;
    lock(bus);
    fork
      begin
        // No parent here by design. This client must wait for unlock.
        rival.start(bus,null,500);
        rival_finished = 1;
      end
      begin
        @(posedge vif.pclk);
        if (!bus.is_blocked(rival)) `uvm_error("LOCK","Unrelated client not blocked")
        // Omitting 'this' would make the child wait for its own ancestor.
        child.start(p_sequencer,this);
        if (rival_finished) `uvm_error("LOCK","Client entered critical section")
        unlock(bus); // release before join, or the rival can never finish
      end
    join
    expect_reg(ral.gain[1],99);
    // grab goes to the front of the arbitration queue. It cannot
    // preempt a transfer already handed to the driver.
    grab(bus);
    wr(ral.gain[1],16);
    ungrab(bus);
    expect_reg(ral.gain[1],16);
  endtask
endclass
