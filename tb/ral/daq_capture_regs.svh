// Keep policy, reset value and bit position together. All software accesses
// are whole words. Mark individual field accesses as non-independent.
`define DAQ_FIELD(F,W,L,P,V,R,RAND_EN) \
  F = uvm_reg_field::type_id::create(`"F`"); \
  F.configure(this,W,L,P,V,R,1,RAND_EN,0); \
  if (V) F.set_compare(UVM_NO_CHECK);

class daq_cap_cfg_reg extends uvm_reg;
  `uvm_object_utils(daq_cap_cfg_reg)
  rand uvm_reg_field enable, watermark_ie, overrun_ie, threshold, channels;
  constraint valid_depth { threshold.value inside {[1:8]}; }
  function new(string name="daq_cap_cfg_reg");
    super.new(name,32,UVM_NO_COVERAGE);
  endfunction
  function void build();
    `DAQ_FIELD(enable,      1,0,"RW",0,0,1)
    `DAQ_FIELD(watermark_ie,1,1,"RW",0,0,1)
    `DAQ_FIELD(overrun_ie,  1,2,"RW",0,0,1)
    `DAQ_FIELD(threshold,   4,4,"RW",0,4,1)
    `DAQ_FIELD(channels,    4,8,"RW",0,15,1)
  endfunction
endclass

class daq_cap_status_reg extends uvm_reg;
  `uvm_object_utils(daq_cap_status_reg)
  uvm_reg_field level, watermark, overrun;
  function new(string name="daq_cap_status_reg");
    super.new(name,32,UVM_NO_COVERAGE);
  endfunction
  function void build();
    `DAQ_FIELD(level,    4,0,"RO", 1,0,0)
    `DAQ_FIELD(watermark,1,4,"RO", 1,0,0)
    `DAQ_FIELD(overrun,  1,5,"W1C",1,0,0)
  endfunction
endclass

// POP and HEAD expose the same record format. Only POP advances the FIFO.
// A RAL mirror can remember the last word seen, never the queue contents.
class daq_record_reg extends uvm_reg;
  `uvm_object_utils(daq_record_reg)
  uvm_reg_field sample_value, channel_id, saturated, tag;
  function new(string name="daq_record_reg");
    super.new(name,32,UVM_NO_COVERAGE);
  endfunction
  function void build();
    `DAQ_FIELD(sample_value,16, 0,"RO",1,0,0)
    `DAQ_FIELD(channel_id,   2,16,"RO",1,0,0)
    `DAQ_FIELD(saturated,    1,18,"RO",1,0,0)
    `DAQ_FIELD(tag,          8,24,"RO",1,0,0)
  endfunction
endclass

class daq_counter_reg extends uvm_reg;
  `uvm_object_utils(daq_counter_reg)
  uvm_reg_field count;
  function new(string name="daq_counter_reg");
    super.new(name,32,UVM_NO_COVERAGE);
  endfunction
  function void build();
    `DAQ_FIELD(count,32,0,"RO",1,0,0)
  endfunction
endclass

class daq_command_reg extends uvm_reg;
  `uvm_object_utils(daq_command_reg)
  uvm_reg_field flush;
  function new(string name="daq_command_reg");
    super.new(name,32,UVM_NO_COVERAGE);
  endfunction
  function void build();
    // A pulse command has no readable state. Always issue an explicit write.
    `DAQ_FIELD(flush,1,0,"WO",1,0,0)
  endfunction
endclass
`undef DAQ_FIELD
