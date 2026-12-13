class apb_item extends uvm_sequence_item;
  `uvm_object_utils(apb_item)
  rand bit write;
  rand bit [31:0] addr, wdata;
  logic [31:0] rdata;
  logic slverr;
  int unsigned wait_cycles;
  constraint aligned { addr[1:0] == 0; }
  function new(string name="apb_item"); super.new(name); endfunction
  virtual function string convert2string();
    return $sformatf("%s @%08h data=%08h err=%b waits=%0d",
        write ? "WR" : "RD", addr, write ? wdata : rdata, slverr, wait_cycles);
  endfunction
endclass

// A separate observation for the cycle-accurate checker. No driver handles
// leak into the scoreboard, including on idle cycles and reset.
class daq_cycle extends uvm_object;
  `uvm_object_utils(daq_cycle)
  bit reset_active;
  logic irq;
  logic [11:0] pins[4];
  apb_item transfer; // null on idle, setup and wait cycles
  function new(string name="daq_cycle"); super.new(name); endfunction
endclass
