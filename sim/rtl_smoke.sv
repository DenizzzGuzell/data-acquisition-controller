// Self-checking pin-level fallback for hosts without a UVM installation.
module rtl_smoke;
  timeunit 1ns; timeprecision 1ps;
  logic pclk = 0, presetn = 0, psel = 0, penable = 0, pwrite = 0;
  logic [31:0] paddr, pwdata, prdata;
  logic [11:0] sample_in [0:3];
  logic pready, pslverr, irq;
  always #5ns pclk = ~pclk;
  daq_controller dut(.*);

  task automatic transfer(bit wr, int unsigned off, logic [31:0] data, bit err=0);
    @(negedge pclk);
    psel = 1;
    pwrite = wr;
    paddr = 32'h4000_0000 + off;
    pwdata = wr ? data : 0;
    @(negedge pclk);
    penable = 1;
    @(posedge pclk);
    if (pready !== 0) $fatal(1,"Missing wait state");
    @(posedge pclk);
    if (pready !== 1 || pslverr !== err) $fatal(1,"Response at %h",paddr);
    if (!wr && !err && prdata !== data)
      $fatal(1,"Read %h expected %h got %h",paddr,data,prdata);
    @(negedge pclk);
    psel = 0;
    penable = 0;
  endtask

  initial begin
    foreach (sample_in[i]) sample_in[i] = 12'(i+1);
    sample_in[3] = 4095;
    repeat (3) @(negedge pclk);
    presetn = 1;
    transfer(0,0,'h100);
    transfer(1,16,0,1);
    transfer(1,44,32);
    transfer(1,8,3);
    transfer(1,0,'h101);
    transfer(1,4,6); // simultaneous clear and last sample
    transfer(0,4,6);
    if (irq !== 1) $fatal(1,"IRQ missing");
    transfer(0,64,16);
    transfer(0,76,65535);
    transfer(0,12,8);
    transfer(0,12,0);
    transfer(1,4,6);
    transfer(0,4,0);
    if (irq !== 0) $fatal(1,"IRQ stuck");
    transfer(1,508,'hface_cafe);
    transfer(0,508,'hface_cafe);
    transfer(1,'h50,'hf47);
    transfer(1,0,'h100);
    transfer(1,0,'h101);
    transfer(1,8,0);
    transfer(0,'h54,20);
    if (irq !== 1) $fatal(1,"Watermark IRQ missing");
    transfer(0,'h5c,'h0100_0010);
    transfer(0,'h58,'h0100_0010);
    if (irq !== 0) $fatal(1,"Watermark IRQ stuck");
    transfer(1,'h64,1);
    transfer(0,'h58,0,1);
    transfer(0,'h60,2);
    $display("PASS: RTL smoke");
    $finish;
  end
endmodule
