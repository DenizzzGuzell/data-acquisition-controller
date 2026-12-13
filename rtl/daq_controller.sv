// Four-channel, one-shot sampler. All bus transfers are full 32-bit words.
// Read data is the value BEFORE the accepting clock edge.
module daq_controller #(
  parameter logic [31:0] BASE = 32'h4000_0000
) (
  input  logic        pclk, presetn, psel, penable, pwrite,
  input  logic [31:0] paddr, pwdata,
  output logic [31:0] prdata,
  output logic        pready, pslverr,
  input  logic [11:0] sample_in [0:3],
  output logic        irq
);
  timeunit 1ns; timeprecision 1ps;
  localparam logic [31:0] VERSION = 32'h0002_0000;
  logic [31:0] ctrl_q, irq_en_q, err_log_q, gain_q [0:3];
  logic [31:0] scratch_mem_q [0:63];
  logic [15:0] result_q [0:3];
  logic busy, done, overflow, waited;
  logic [1:0] channel;
  logic [8:0] ticks;
  logic [19:0] product;
  logic [8:0] period;
  logic [31:0] offset;
  logic bad, accept, wr, rd;
  logic [3:0] new_error;

  logic [31:0] cap_cfg, head, scan_count, drop_count, payload;
  logic [3:0] level;
  logic watermark, overrun, push, pop, flush, drop;
  logic [15:0] clipped;
  logic [3:0] channel_mask;

  assign channel_mask = cap_cfg[11:8];
  assign clipped = |product[19:16] ? 16'hffff : product[15:0];
  assign watermark = level >= cap_cfg[7:4];
  assign push = busy && ticks == 1 && cap_cfg[0] && channel_mask[channel];
  assign pop = rd && offset == 'h58;
  assign flush = wr && offset == 'h64 && pwdata[0];
  // A scan tag is shared by all four channels, including the final sample.
  assign payload = {scan_count[7:0],5'b0,|product[19:16],channel,clipped};

  daq_sample_fifo u_fifo (
    .clk(pclk), .rst_n(presetn), .flush, .push, .pop, .payload, .head, .level, .drop
  );

  always_ff @(posedge pclk or negedge presetn) begin
    if (!presetn) begin
      cap_cfg <= 'hf40;
      overrun <= 0;
      scan_count <= 0;
      drop_count <= 0;
    end else begin
      if (wr && offset == 'h50) cap_cfg <= pwdata & 32'hff7;
      if (busy && ticks == 1 && channel == 3) scan_count <= scan_count + 1'b1;
      // A lost sample takes precedence over a simultaneous acknowledgement.
      if (drop) begin
        overrun <= 1;
        if (!(&drop_count)) drop_count <= drop_count + 1'b1;
      end else if (wr && offset == 'h54 && pwdata[5]) overrun <= 0;
    end
  end

  assign offset = paddr - BASE;
  assign irq = (done && irq_en_q[0]) || (overflow && irq_en_q[1]) ||
               (watermark && cap_cfg[1]) || (overrun && cap_cfg[2]);
  assign product = sample_in[channel] * gain_q[channel][7:0];
  assign new_error = (busy && ticks == 1 && |product[19:16])
                     ? (4'b0001 << channel) : 4'b0;

  // One wait cycle on every access. No request is accepted in setup.
  always_ff @(posedge pclk or negedge presetn)
    if (!presetn) waited <= 0;
    else waited <= psel && penable && !waited;
  assign pready  = waited && psel && penable;
  assign pslverr = pready && bad;
  assign accept  = pready && !bad;
  assign wr = accept && pwrite;
  assign rd = accept && !pwrite;

  always_comb begin
    case (ctrl_q[2:1])
      1: period = {ctrl_q[15:8], 1'b0};
      2: period = ({1'b0,ctrl_q[15:8]} + 9'd1) >> 1;
      default: period = {1'b0,ctrl_q[15:8]};
    endcase
  end

  always_comb begin
    bad = |offset[1:0];
    prdata = 0;
    case (offset)
      'h00: begin
        prdata = ctrl_q;
        if (pwrite && (busy || pwdata[2:1] == 3 || pwdata[15:8] == 0))
          bad = 1;
      end
      'h04: prdata = {29'b0, overflow, done, busy};
      'h08: prdata = irq_en_q;
      'h0c: begin prdata = err_log_q; bad = pwrite; end
      'h10: begin prdata = VERSION; bad = pwrite; end
      'h50: begin
        prdata = cap_cfg;
        if (pwrite && (busy || pwdata[7:4] == 0 || pwdata[7:4] > 8)) bad = 1;
      end
      'h54: prdata = {26'b0,overrun,watermark,level};
      'h58: begin prdata = head; bad = pwrite || level == 0; end
      'h5c: begin prdata = head; bad = pwrite; end
      'h60: begin prdata = scan_count; bad = pwrite; end
      'h64: bad = !pwrite || busy;
      'h68: begin prdata = drop_count; bad = pwrite; end
      default: begin
        if (offset >= 'h20 && offset <= 'h2c) begin
          prdata = gain_q[offset[3:2]];
          bad |= busy && pwrite;
        end else if (offset >= 'h40 && offset <= 'h4c) begin
          prdata = {16'b0,result_q[offset[3:2]]};
          bad |= pwrite;
        end else if (offset >= 'h100 && offset <= 'h1fc)
          prdata = scratch_mem_q[offset[7:2]];
        else bad = 1;
      end
    endcase
  end

  // Scratch contents survive reset. No read-before-write guarantee.
  always_ff @(posedge pclk)
    if (presetn && wr && offset >= 'h100 && offset <= 'h1fc)
      scratch_mem_q[offset[7:2]] <= pwdata;

  always_ff @(posedge pclk or negedge presetn) begin
    if (!presetn) begin
      ctrl_q <= 32'h100;
      irq_en_q <= 0;
      err_log_q <= 0;
      busy <= 0;
      done <= 0;
      overflow <= 0;
      ticks <= 0;
      channel <= 0;
      for (int i=0; i<4; i++) begin
        gain_q[i] <= 16;
        result_q[i] <= 0;
      end
    end else begin
      if (wr && offset == 'h08) irq_en_q <= pwdata & 3;
      if (wr && offset >= 'h20 && offset <= 'h2c)
        gain_q[offset[3:2]] <= pwdata & 'hff;

      // Set dominates clear if software acknowledges on a sampling edge.
      if (wr && offset == 'h04) begin
        if (pwdata[1]) done <= 0;
        if (pwdata[2]) overflow <= 0;
      end
      err_log_q <= ((rd && offset == 'h0c) ? 32'b0 : err_log_q)
                   | {28'b0,new_error};

      if (wr && offset == 0) begin
        ctrl_q <= pwdata & 32'h0000_ff07;
        if (pwdata[0] && !ctrl_q[0]) begin
          // Use the incoming configuration on the start edge.
          busy <= 1;
          channel <= 0;
          case (pwdata[2:1])
            1: ticks <= {pwdata[15:8],1'b0};
            2: ticks <= ({1'b0,pwdata[15:8]} + 9'd1) >> 1;
            default: ticks <= {1'b0,pwdata[15:8]};
          endcase
        end
      end else if (busy) begin
        if (ticks == 1) begin
          result_q[channel] <= clipped;
          if (|new_error) overflow <= 1;
          if (channel == 3) begin
            busy <= 0;
            done <= 1;
          end else begin
            ticks <= period;
            channel <= channel + 1'b1;
          end
        end else ticks <= ticks - 1'b1;
      end
    end
  end
endmodule
