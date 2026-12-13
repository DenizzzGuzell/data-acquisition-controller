# DAQ-TP | Verification test plan

**Baseline 2.0.0** · DUT `daq_controller` · top `tb_top` · configuration `daq_config`

## Entry and execution

1. Freeze the revision, record simulator, UVM, OS and compiler versions and validate the [matrix](../verification/traceability.csv) with `make check-plan`. Review changes against [DAQ-REQ](requirements.md).
2. Use the [runbook](runbook.md) to inspect commands, elaborate and check basic traffic. The standalone RTL smoke is an integration aid. It provides no UVM or functional coverage credit.
3. Execute the full Xcelium suite at seed 17 with 12 iterations. Run TC-003 and TC-018 again at seeds 83, 211 and 997 with 64 iterations each. The seed set is a proposed starting point. Add directed or random stimulus for unresolved coverage holes.
4. Use one row per execution in a **copy** of [test_results.csv](../verification/templates/test_results.csv). Record additional seeds, reproductions and retests separately. Keep the original failing artifacts.

## Common preconditions and oracle

All UVM tests start from a dedicated active APB agent, one wait cycle, a 10 ns clock and pins [1, 2, 3, 4]. The base test resets hardware for four cycles, resets the register model, then checks readable reset state. A second reset retains scratch contents. No scoreboarding or IRQ checks may be disabled for acceptance.

The monitor samples pins before NBA updates. The [scoreboard](../tb/env/daq_scoreboard.svh) predicts independently from accepted and rejected traffic and pin values. It checks bus errors, read data, elapsed waits, interrupt level, record order on observable reads and scan completion. Directed sequences add independent expected values. The [property module](../tb/interfaces/daq_properties.sv) checks internal timing and otherwise hard-to-observe coincidences. TC-020 injects known values through an explicit side channel, then checks the actual state by reading APB.

| ID | UVM test | Procedure after reset | Expected behavior |
| --- | --- | --- | --- |
| TC-001 | `daq_functional_test` | Use pins 1, 2, 3, 4095 with gains 10, 20, 30, 40. Set CTRL via fields to 0x805. Acknowledge interrupts separately. Sweep RAM forwards then backwards. | Results 10, 40, 90, 65535. STATUS 6 then 4 then 0. ERR_LOG 8 then 0. All 64 words match. |
| TC-002 | `daq_reset_test` | Write RAM[5], gain 2 and IRQ_EN. Complete a scan and issue another physical and RAL reset. | Reset defaults restored. RAM[5] remains 0xdeadbeef. |
| TC-003 | `daq_random_test` | Randomize input pins, legal profile, masks and gains. Repeat with rearm, RC read and status clear. | Each CTRL matches the saved value. All result reads agree with the independent model. The second RC read is zero. |
| TC-004 | `daq_prediction_test` | Stage MODE=2, read CTRL, inject a raw write of 0x204, then use direct prediction and reread. | The first read discards pending changes. Explicit prediction follows the raw write. A direct prediction changes no pins. |
| TC-005 | `daq_auto_prediction_test` | Enable map auto prediction. Repeat TC-004 with the explicit predictor disconnected. | Mirror stays at 0x100 through the raw write. The next RAL read restores 0x204. |
| TC-006 | `daq_lock_test` | Lock APB, launch an unrelated priority-500 writer and a child that writes and reads 42. Release and exercise grab. | Child finishes first. Rival writes 99 after release. Final GAIN[1] is 16. |
| TC-007 | `daq_fifo_test` | Queue priorities 10 then 200 behind a staging lock using FIFO arbitration. Release after three falling edges. | Low priority completes first. GAIN[0] ends at 77. This test exercises sequencer order. |
| TC-008 | `daq_strict_test` | Repeat TC-007 with STRICT_FIFO arbitration. | Priority 200 completes first. The later completion leaves GAIN[0] at 11. |
| TC-009 | `daq_negative_test` | Use raw traffic to access a hole, unaligned RAM, protected ports, invalid mode or D, and active configuration including a final-edge CTRL write. | Each illegal transfer reports PSLVERR. Configuration is retained and the running conversion completes. |
| TC-010 | `daq_collision_test` | Select P=1. Align first a STATUS acknowledgement and then an ERR_LOG read to channel 3 saturation in separate scans. | STATUS remains 6. The colliding RC read returns zero. Subsequent reads return 8 then zero. |
| TC-011 | `daq_backdoor_test` | Overflow channel 0. Peek the log before and after a frontdoor read. Deposit gain 77 then restore 32. | Peek returns 1 before RC and 0 afterwards. The frontdoor confirms restored gain. |
| TC-012 | `daq_capture_test` | Capture all channels at threshold four. Compare 257 and 258 times 255. Then select channels 1 and 3, disable capture with records pending and finally saturate all channels. | 65535 is flagged only for the greater product. HEAD is repeatable. Level IRQ follows occupancy. Selected records preserve tags. Empty POP fails. |
| TC-013 | `daq_exchange_test` | Fill eight entries. At P=4 align a pop to a channel 0 push. Repeat with W1C, then lose four more records. Drain and collide an empty POP with a push. | No loss on full exchange. Loss wins over W1C. DROP_COUNT reaches 5. Old entries precede tag 2. The empty read fails and tag 5 remains readable. |
| TC-014 | `daq_protection_test` | Probe bad thresholds, reserved bits, directions and busy writes. Overflow the queue. Write COMMAND=0 then 1. Disable all channels. | CAP_CFG reads 0xf47 after masking. Flush retains overrun, 4 losses and 3 scans. All-zero channel selection yields no record. |
| TC-015 | `daq_rollover_test` | Complete 254 unbuffered scans, select channel 3 and drain one record on each of four scans. | Tags are 254, 255, 0 and 1. SCAN_COUNT is 258 with no losses. |
| TC-016 | `daq_timing_test` | Exercise every legal mode with D=1, 3, 17, 64 and 255. Rewrite the enabled CTRL after each completion. | One scan per rising transition, 15 total. Polling observes correct deadlines. Disabled capture stays empty. |
| TC-017 | `daq_live_reset_test` | Change inputs nine clocks into a P=8 scan. During the next P=16 scan reset after the first capture, between transactions. Restart. | First record retains 16. Later channels use new pins. Partial data, alarm and counters clear. New scan ends at count 1 with RESULT[3]=1648. |
| TC-018 | `daq_stream_stress_test` | Randomize capture mask, threshold, gains and pins. Drain a random legal count per scan and occasionally acknowledge or flush. Drain at end. | Every observed record and lost count agrees with the queue. HEAD ends at zero. Scan count equals ITERS. |
| TC-019 | `daq_service_test` | Reach the four-word watermark. Hold the physical sequencer lock during a status check and four HEAD/POP pairs. Start an unrelated RAM writer. | Writer stays blocked throughout service. After release RAM[0] reads 0x1234abcd, IRQ is low and the queue is empty. |
| TC-020 | `daq_counter_boundary_test` | While idle and empty, preload both counters to 0xfffffffe and notify the model. Read them back. Capture three scans without draining. | SCAN_COUNT advances through 0xffffffff and zero to 1. DROP_COUNT stops at 0xffffffff through flush. The first tag is 254. |

## Acceptance and failure handling

Each applicable test must reach its test-specific completion marker and exactly one UVM summary with zero errors and fatals, no failed assertions, a successful process exit, matching directed observations and no unreviewed warnings. A timeout, missing evidence, unavailable license or skipped required profile leaves that run unresolved. Use waveform windows around the first mismatch. Check the APB acceptance edge before inspecting any predicted value. Retain test, seed, command, log and source revision in the [defect register](../verification/templates/defects.csv). Reproduce at the original seed after correction and rerun impacted cases.

TC-011 and TC-020 require HDL access in Xcelium. The portable profile omits these cases, assertion instrumentation and covergroups. Full acceptance requires the [coverage plan](coverage_plan.md) and a signed [review](../verification/templates/release_review.md).
