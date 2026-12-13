// The scoreboard owns its state. It never consults the register mirror.
// Absolute sample deadlines make this an alternate implementation of
// the RTL countdown. Compare the pre-edge observation, then advance time.
// A dedicated test can accelerate 32-bit boundary cases with two deposits.
typedef struct packed {
  bit [31:0] scans;
  bit [31:0] drops;
} daq_preload_t;
`uvm_analysis_imp_decl(_preload)

class daq_scoreboard extends uvm_subscriber #(daq_cycle);
  `uvm_component_utils(daq_scoreboard)
  daq_check_config cfg;
  uvm_analysis_imp_preload #(daq_preload_t, daq_scoreboard) preload_in;
  int unsigned ctrl, mask, errors, gain[4], result[4], mem[64];
  // Model FIFO order with a queue, independent of the physical ring pointers.
  bit [31:0] records[$];
  bit overrun;
  int unsigned capture, scans, drops, pops, flushes, lost_total, stored;
  int unsigned discarded; // data invalidated by reset or flush
  bit initialized[64];
  bit busy, done, overflow;
  longint unsigned cycle_no, deadline;
  int unsigned channel, spacing, transfers, reads, rejected, conversions;
  function void write_preload(daq_preload_t value);
    if (busy || records.size() != 0)
      `uvm_fatal("PRELOAD","Counter injection requires idle and empty")
    scans = value.scans;
    drops = value.drops;
  endfunction
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    preload_in = new("preload_in",this);
    if (!uvm_config_db#(daq_check_config)::get(this,"","cfg",cfg))
      `uvm_fatal("CFG","Missing checker settings")
  endfunction

  function void reset_state();
    ctrl = 'h100;
    mask = 0;
    discarded += records.size();
    records.delete();
    capture = 'hf40;
    scans = 0;
    drops = 0;
    overrun = 0;
    errors = 0;
    busy = 0;
    done = 0;
    overflow = 0;
    foreach (gain[i]) begin gain[i] = 16; result[i] = 0; end
    // Scratch RAM has no reset. Keep the written-address mask too.
  endfunction

  function bit above_threshold();
    return records.size() >= int'(capture[7:4]);
  endfunction

  function void check_transfer(apb_item tr);
    int unsigned off, index, expected_data, divisor;
    bit reject, compare_read, start_edge;
    transfers++;
    off = tr.addr - DAQ_BASE;
    index = (off / 4) % 4;
    compare_read = !tr.write;
    if (!tr.write) reads++;
    if (tr.wait_cycles != cfg.expected_waits)
      `uvm_error("WAIT",tr.convert2string())
    reject = (off % 4 != 0);
    case (off)
      0: begin
        expected_data = ctrl;
        reject = tr.write && (busy || tr.wdata[15:8]==0 || tr.wdata[2:1]==3);
      end
      4: expected_data = {29'b0,overflow,done,busy};
      8: expected_data = mask;
      12: begin expected_data = errors; reject = tr.write; end
      16: begin expected_data = 'h20000; reject = tr.write; end
      32,36,40,44: begin expected_data = gain[index]; reject = tr.write && busy; end
      64,68,72,76: begin expected_data = result[index]; reject = tr.write; end
      80: begin
        expected_data = capture;
        reject = tr.write && (busy || !(tr.wdata[7:4] inside {[1:8]}));
      end
      84: expected_data = records.size() + (above_threshold() ? 16 : 0) + (overrun ? 32 : 0);
      88,92: begin
        reject = tr.write || (off == 88 && records.size() == 0);
        if (records.size() > 0) expected_data = records[0];
      end
      96: begin expected_data = scans; reject = tr.write; end
      100: reject = !tr.write || busy;
      104: begin expected_data = drops; reject = tr.write; end
      default: begin
        if (off inside {[256:508]}) begin
          index = (off - 256)/4;
          expected_data = mem[index];
          compare_read &= initialized[index];
        end else reject = 1;
      end
    endcase
    if (tr.slverr !== reject)
      `uvm_error("DECODE",$sformatf("expected error=%b %s",reject,tr.convert2string()))
    if (reject) begin rejected++; return; end
    if (compare_read && tr.rdata !== expected_data)
      `uvm_error("READ",$sformatf("expected=%08h %s",expected_data,tr.convert2string()))
    if (!tr.write) begin
      if (off == 12) errors = 0;
      if (off == 88) begin
        void'(records.pop_front());
        pops++;
      end
      return;
    end
    case (off)
      0: begin
        start_edge = tr.wdata[0] && !ctrl[0];
        ctrl = tr.wdata & 'hff07;
        if (start_edge) begin
          busy = 1;
          channel = 0;
          divisor = int'(ctrl[15:8]);
          case (ctrl[2:1])
            1: spacing = divisor * 2;
            2: spacing = (divisor + 1)/2;
            default: spacing = divisor;
          endcase
          deadline = cycle_no + spacing;
        end
      end
      4: begin
        done &= !tr.wdata[1];
        overflow &= !tr.wdata[2];
      end
      8: mask = tr.wdata & 3;
      32,36,40,44: gain[index] = tr.wdata & 255;
      80: capture = tr.wdata & 'hff7;
      84: if (tr.wdata[5]) overrun = 0;
      100: if (tr.wdata[0]) begin
        discarded += records.size();
        records.delete();
        flushes++;
      end
      default: begin mem[index] = tr.wdata; initialized[index] = 1; end
    endcase
  endfunction

  virtual function void write(daq_cycle t);
    int unsigned scaled;
    bit expected_irq;
    cycle_no++;
    if (t.reset_active) begin reset_state(); return; end
    expected_irq = (mask[0] && done) || (mask[1] && overflow) ||
                   (capture[1] && above_threshold()) || (capture[2] && overrun);
    if (cfg.check_irq && t.irq !== expected_irq)
      `uvm_error("IRQ",$sformatf("cycle %0d expected=%b got=%b",cycle_no,expected_irq,t.irq))
    if (t.transfer != null) check_transfer(t.transfer);
    // A sample coincident with a clear wins. Inputs can change mid-scan.
    if (busy && cycle_no == deadline) begin
      if ($isunknown(t.pins[channel])) `uvm_error("PIN","Unknown sample input")
      scaled = int'(t.pins[channel]) * gain[channel];
      if (scaled > 65535) begin
        result[channel] = 65535;
        overflow = 1;
        errors[channel] = 1;
      end else result[channel] = scaled;
      // A successful bus pop already freed its slot on this edge.
      if (capture[0] && capture[8+channel]) begin
        if (records.size() == 8) begin
          overrun = 1;
          if (drops != '1) drops++;
          lost_total++;
        end else begin
          records.push_back((scans << 24) | (channel << 16) |
                            (scaled > 65535 ? 'h40000 : 0) | result[channel]);
          stored++;
        end
      end
      channel++;
      if (channel == 4) begin
        conversions++;
        scans++;
        done = 1;
        busy = 0;
      end else deadline += spacing;
    end
  endfunction

  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (!transfers || !reads || busy) `uvm_error("END","Empty traffic, no reads or unfinished scan")
    if (stored != pops + discarded + records.size())
      `uvm_error("ACCOUNTING","Capture accounting mismatch")
    `uvm_info("BUFFER",$sformatf("stored=%0d popped=%0d discarded=%0d lost=%0d level=%0d flushes=%0d",
              stored,pops,discarded,lost_total,records.size(),flushes),UVM_LOW)
    `uvm_info("COUNTS",$sformatf("transfers=%0d reads=%0d rejected=%0d scans=%0d",
              transfers,reads,rejected,conversions),UVM_LOW)
  endfunction
endclass
