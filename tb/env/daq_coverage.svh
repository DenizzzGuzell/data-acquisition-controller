class daq_coverage extends uvm_subscriber #(apb_item);
  `uvm_component_utils(daq_coverage)
  int unsigned bin_hits[3][3];
  int unsigned accepted, rejected;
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
`endif
  function new(string name,uvm_component parent);
    super.new(name,parent);
`ifndef DAQ_PORTABLE
    config_cg = new();
    bus_cg = new();
`endif
  endfunction
  virtual function void write(apb_item t);
    int unsigned bucket;
`ifndef DAQ_PORTABLE
    bus_cg.sample(t.write,t.slverr,t.rdata[2:0],
      !t.write && !t.slverr && t.addr == DAQ_BASE+4);
`endif
    if (t.slverr !== 0) begin rejected++; return; end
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
    `uvm_info("COV",$sformatf("accepted=%0d rejected=%0d mode x divider counts=%p",
              accepted,rejected,bin_hits),UVM_LOW)
  endfunction
endclass
