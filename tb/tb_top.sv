module tb_top;
  timeunit 1ns; timeprecision 1ps;
  import uvm_pkg::*;
  import daq_pkg::*;
  bit clk;
  always #5ns clk = ~clk;
  apb_if bus(clk);
  daq_controller #(.BASE(DAQ_BASE)) dut (
    .pclk(clk), .presetn(bus.presetn), .paddr(bus.paddr),
    .psel(bus.psel), .penable(bus.penable), .pwrite(bus.pwrite),
    .pwdata(bus.pwdata), .prdata(bus.prdata), .pready(bus.pready),
    .pslverr(bus.pslverr), .irq(bus.irq), .sample_in(bus.sample_in)
  );
  initial begin
    bus.presetn = 0;
    bus.psel = 0;
    bus.penable = 0;
    bus.pwrite = 0;
    bus.paddr = 0;
    bus.pwdata = 0;
    foreach (bus.sample_in[i]) bus.sample_in[i] = 12'(i+1);
    uvm_config_db#(virtual apb_if)::set(null,"uvm_test_top","vif",bus);
    run_test();
  end
  // A bus timeout cannot catch deadlock before the first driver grant.
  initial begin
    #5ms;
    $fatal(1,"DAQ global watchdog expired");
  end
endmodule
