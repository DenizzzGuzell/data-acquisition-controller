// Synchronous, first-word-visible FIFO. A full exchange reads the old head
// before the nonblocking write replaces that slot with the newest record.
module daq_sample_fifo (
  input  logic        clk, rst_n, flush,
  input  logic        push, pop,
  input  logic [31:0] payload,
  output logic [31:0] head,
  output logic [3:0]  level,
  output logic        drop
);
  timeunit 1ns; timeprecision 1ps;
  logic [31:0] storage [0:7];
  logic [2:0] wr_ptr, rd_ptr;
  logic take, put;

  assign take = pop && level != 0;
  assign put  = push && (level < 8 || take);
  assign drop = push && !put && !flush;
  assign head = level == 0 ? 32'b0 : storage[rd_ptr];

  // Clearing pointers invalidates every entry. A data-array reset is unnecessary.
  always_ff @(posedge clk)
    if (rst_n && put && !flush) storage[wr_ptr] <= payload;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      wr_ptr <= 0;
      rd_ptr <= 0;
      level <= 0;
    end else if (flush) begin
      wr_ptr <= 0;
      rd_ptr <= 0;
      level <= 0;
    end else begin
      if (take) rd_ptr <= rd_ptr + 1'b1;
      if (put) wr_ptr <= wr_ptr + 1'b1;
      case ({put,take})
        2'b10: level <= level + 1'b1;
        2'b01: level <= level - 1'b1;
        default: level <= level;
      endcase
    end
  end
endmodule
