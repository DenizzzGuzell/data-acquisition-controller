interface apb_if(input logic pclk);
  timeunit 1ns; timeprecision 1ps;
  logic presetn, psel, penable, pwrite, pready, pslverr, irq;
  logic [31:0] paddr, pwdata, prdata;
  logic [11:0] sample_in [0:3];

  // The testbench drives on falling edges. All consumers sample the
  // completing transfer at the rising edge, before the DUT's NBA updates.
  task automatic reset_bus();
    @(negedge pclk);
    presetn = 0;
    repeat (4) @(negedge pclk);
    presetn = 1;
    @(posedge pclk);
  endtask

`ifndef DAQ_PORTABLE
  default clocking cb @(posedge pclk); endclocking
  default disable iff (!presetn);
  a_valid_write: assert property (psel && pwrite |-> !$isunknown(pwdata));
  a_valid_read: assert property (pready && !pslverr && !pwrite &&
    (paddr < 32'h4000_0100) |-> !$isunknown(prdata));
  a_access: assert property (penable |-> psel);
  a_setup: assert property (psel && !penable |=> psel && penable &&
    $stable({paddr,pwrite,pwdata}));
  a_wait: assert property (psel && penable && !pready |=>
    psel && penable && $stable({paddr,pwrite,pwdata}));
  a_exit: assert property (psel && penable && pready |=> !penable);
  a_error: assert property (pslverr |-> psel && penable && pready);
  a_known: assert property (psel && penable |->
    !$isunknown({pready,paddr,pwrite,pslverr}));
  c_wait: cover property (psel && penable && !pready ##1 pready);
`endif
endinterface
