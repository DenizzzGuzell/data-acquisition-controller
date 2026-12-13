// The scoreboard owns its state. It never consults the register mirror.
// Absolute sample deadlines make this an alternate implementation of
// the RTL countdown. Compare the pre-edge observation, then advance time.
class daq_scoreboard extends uvm_subscriber #(daq_cycle);
  `uvm_component_utils(daq_scoreboard)
  daq_check_config cfg;
  int unsigned ctrl, mask, errors, gain[4], result[4], mem[64];
  bit initialized[64];
  bit busy, done, overflow;
  longint unsigned cycle_no, deadline;
  int unsigned channel, spacing, transfers, reads, rejected, conversions;
  function new(string name,uvm_component parent); super.new(name,parent); endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(daq_check_config)::get(this,"","cfg",cfg))
      `uvm_fatal("CFG","Missing checker settings")
  endfunction

  function void reset_state();
    ctrl = 'h100;
    mask = 0;
    errors = 0;
    busy = 0;
    done = 0;
    overflow = 0;
    foreach (gain[i]) begin gain[i] = 16; result[i] = 0; end
    // Scratch RAM has no reset. Keep the written-address mask too.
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
      16: begin expected_data = 'h10203; reject = tr.write; end
      32,36,40,44: begin expected_data = gain[index]; reject = tr.write && busy; end
      64,68,72,76: begin expected_data = result[index]; reject = tr.write; end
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
      default: begin mem[index] = tr.wdata; initialized[index] = 1; end
    endcase
  endfunction

  virtual function void write(daq_cycle t);
    int unsigned scaled;
    bit expected_irq;
    cycle_no++;
    if (t.reset_active) begin reset_state(); return; end
    expected_irq = (mask[0] && done) || (mask[1] && overflow);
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
      channel++;
      if (channel == 4) begin
        conversions++;
        done = 1;
        busy = 0;
      end else deadline += spacing;
    end
  endfunction

  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (!transfers || !reads || busy) `uvm_error("END","Empty traffic, no reads or unfinished scan")
    `uvm_info("COUNTS",$sformatf("transfers=%0d reads=%0d rejected=%0d scans=%0d",
              transfers,reads,rejected,conversions),UVM_LOW)
  endfunction
endclass
