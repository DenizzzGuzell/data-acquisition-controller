// White-box properties complement the independent black-box APB checker.
// Bind leaves the synthesizable file set free of verification dependencies.
`ifndef DAQ_PORTABLE
module daq_properties (
  input logic pclk, presetn, busy, done, overflow, overrun, push, pop, flush, drop,
  input logic wr, rd, irq, watermark,
  input logic [1:0] channel,
  input logic [3:0] level,
  input logic [8:0] ticks, period,
  input logic [31:0] scan_count, drop_count, cap_cfg, head, offset, pwdata,
  input logic [31:0] irq_en_q, err_log_q,
  input logic [3:0] new_error
);
  timeunit 1ns; timeprecision 1ps;
  default clocking ck @(posedge pclk); endclocking
  default disable iff (!presetn);

  a_bounds: assert property (level <= 8 && cap_cfg[7:4] inside {[1:8]});
  a_start: assert property ($rose(busy) |-> channel == 0 && ticks == period);
  a_countdown: assert property (busy && ticks > 1 |=>
    busy && ticks == $past(ticks)-1 && $stable(channel));
  a_step: assert property (busy && ticks == 1 && channel < 3 |=>
    busy && ticks == period && channel == $past(channel)+1);
  a_finish: assert property (busy && ticks == 1 && channel == 3 |=>
    !busy && done && scan_count == $past(scan_count)+32'd1);
  a_new_error: assert property (|new_error |=>
    overflow && ((err_log_q[3:0] & $past(new_error)) == $past(new_error)));
  a_irq: assert property (irq == ((done && irq_en_q[0]) ||
    (overflow && irq_en_q[1]) || (cap_cfg[1] && watermark) || (cap_cfg[2] && overrun)));

  a_pop_valid: assert property (pop |-> level > 0);
  a_head_stable: assert property (level != 0 && !pop && !flush |=> $stable(head));
  a_flush: assert property (flush |=> level == 0 && head == 0);
  a_exchange: assert property (push && pop |-> !drop);
  a_exchange_level: assert property (push && pop |=> $stable(level));
  a_push_only: assert property (push && !pop && level < 8 |=> level == $past(level)+1);
  a_pop_only: assert property (pop && !push |=> level == $past(level)-1);
  a_drop: assert property (push && !pop && level == 8 |-> drop);
  a_loss_count: assert property (drop |=> overrun && level == 8 &&
    drop_count == ($past(drop_count) == '1 ? 32'hffff_ffff : $past(drop_count)+32'd1));
  a_loss_clear: assert property (wr && offset == 'h54 && pwdata[5] && !drop |=> !overrun);

  c_full_exchange: cover property (push && pop && level == 8);
  c_drop_clear: cover property (drop && wr && offset == 'h54 && pwdata[5]);
  c_w1c: cover property (busy && channel == 3 && ticks == 1 &&
                          wr && offset == 4 && pwdata[1]);
  c_rc: cover property (rd && offset == 12 && |new_error);
  c_counter_wrap: cover property (busy && channel == 3 && ticks == 1 && scan_count == '1);
  c_loss_limit: cover property (drop && drop_count == '1);
  c_wrap: cover property (busy && channel == 3 && ticks == 1 && scan_count[7:0] == 255);
endmodule

bind daq_controller daq_properties u_daq_properties (.*);
`endif
