class daq_coverage extends uvm_subscriber #(apb_item);
  `uvm_component_utils(daq_coverage)
  int unsigned bin_hits[3][3];
  int unsigned accepted, rejected;
  int unsigned popped[4], clips, empty_errors, overrun_reads, flush_commands;
`ifndef DAQ_PORTABLE
  covergroup config_cg with function sample(bit en, bit [1:0] mode, bit [7:0] div);
    option.per_instance = 1;
    enable_cp: coverpoint en;
    mode_cp: coverpoint mode {
      bins normal = {0}; bins slow = {1}; bins fast = {2};
      illegal_bins reserved = {3};
    }
    div_cp: coverpoint div {
      bins minimum = {1}; bins short_period = {[2:16]};
      bins mid_period = {[17:63]}; bins long_period = {[64:254]};
      bins maximum = {255};
      illegal_bins zero = {0};
    }
    operating_points: cross mode_cp,div_cp;
    activation: cross enable_cp,mode_cp;
  endgroup
  covergroup bus_cg with function sample(bit wr,bit err,bit [2:0] flags,bit status_read);
    option.per_instance = 1;
    rw: coverpoint wr;
    fault: coverpoint err;
    outcome: cross rw,fault;
    status_bits: coverpoint flags iff (status_read) {
      bins idle = {0}; bins active = {1}; bins complete = {2};
      bins saturated = {6}; bins other[] = default;
    }
  endgroup
  // Sample only completed transactions. Idle bus values are meaningless.
  covergroup stream_cg with function sample(bit [31:0] word);
    option.per_instance = 1;
    channel_cp: coverpoint word[17:16];
    clip_cp: coverpoint word[18];
    by_channel: cross channel_cp,clip_cp;
    tag_cp: coverpoint word[31:24] {
      bins zero = {0}; bins middle = {[1:254]}; bins last = {255};
    }
    value_cp: coverpoint word[15:0] {
      bins zero = {0}; bins in_range = {[1:65534]}; bins limit = {65535};
    }
  endgroup
  covergroup buffer_cg with function sample(bit [5:0] state);
    option.per_instance = 1;
    occupancy: coverpoint state[3:0] {
      bins empty = {0}; bins partial = {[1:7]}; bins full = {8};
      illegal_bins corrupt = {[9:15]};
    }
    watermark: coverpoint state[4];
    loss: coverpoint state[5];
    alarm_pairs: cross watermark,loss;
  endgroup
  covergroup policy_cg with function sample(bit [11:0] policy);
    option.per_instance = 1;
    threshold: coverpoint policy[7:4] {
      bins low = {1}; bins middle = {[2:7]}; bins high = {8};
    }
    selection: coverpoint policy[11:8] {
      bins none = {0}; bins sparse = {[1:14]}; bins all_channels = {15};
    }
    capture_enable: coverpoint policy[0];
    masks: coverpoint policy[2:1];
  endgroup
`endif
  function new(string name,uvm_component parent);
    super.new(name,parent);
`ifndef DAQ_PORTABLE
    config_cg = new();
    bus_cg = new();
    stream_cg = new();
    buffer_cg = new();
    policy_cg = new();
`endif
  endfunction
  virtual function void write(apb_item t);
    int unsigned bucket;
`ifndef DAQ_PORTABLE
    bus_cg.sample(t.write,t.slverr,t.rdata[2:0],
      !t.write && !t.slverr && t.addr == DAQ_BASE+4);
`endif
    if (t.slverr !== 0) begin
      rejected++;
      if (!t.write && t.addr == DAQ_BASE+'h58) empty_errors++;
      return;
    end
    if (!t.write && t.addr == DAQ_BASE+'h58) begin
      popped[t.rdata[17:16]]++;
      if (t.rdata[18]) clips++;
`ifndef DAQ_PORTABLE
      stream_cg.sample(t.rdata);
`endif
    end
    if (!t.write && t.addr == DAQ_BASE+'h54) begin
      if (t.rdata[5]) overrun_reads++;
`ifndef DAQ_PORTABLE
      buffer_cg.sample(t.rdata[5:0]);
`endif
    end
    if (t.write && t.addr == DAQ_BASE+'h64 && t.wdata[0]) flush_commands++;
`ifndef DAQ_PORTABLE
    if (t.write && t.addr == DAQ_BASE+'h50) policy_cg.sample(t.wdata[11:0]);
`endif
    accepted++;
    if (t.write && t.addr == DAQ_BASE) begin
      bucket = t.wdata[15:8] <= 16 ? 0 : (t.wdata[15:8] < 64 ? 1 : 2);
      if (t.wdata[2:1] < 3) bin_hits[t.wdata[2:1]][bucket]++;
`ifndef DAQ_PORTABLE
      config_cg.sample(t.wdata[0],t.wdata[2:1],t.wdata[15:8]);
`endif
    end
  endfunction
  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("CAP_COV",$sformatf("popped=%p clipped=%0d empty_errors=%0d overrun_reads=%0d flush=%0d",
              popped,clips,empty_errors,overrun_reads,flush_commands),UVM_LOW)
    `uvm_info("COV",$sformatf("accepted=%0d rejected=%0d mode x divider counts=%p",
              accepted,rejected,bin_hits),UVM_LOW)
  endfunction
endclass
