# DAQ-CP | Coverage and closure plan

**Baseline 2.0.0** · Planning targets only

Use the [matrix](../verification/traceability.csv) to select stimulus. For each objective, attach data in a copy of [coverage_results.csv](../verification/templates/coverage_results.csv). Leave numeric columns empty for objectives assessed by inspection and record the reviewed trace and disposition. Keep percentages for individual metrics separate.

| ID | Objective | Instrument or evidence | Target and review |
| --- | --- | --- | --- |
| COV-001 | APB outcome | `bus_cg.outcome` | Both access directions crossed with success and error. Require all four combinations. |
| COV-002 | Scan timing | `config_cg.operating_points` and `activation` | All 15 legal mode by divisor buckets and all six enable by mode pairs. Use directed D values 1, 3, 17, 64, 255. |
| COV-003 | Status | `bus_cg.status_bits` | Observe 0, 1, 2, 6. Retain other encodings for debug. Illegal and default bins do not add closure credit. |
| COV-004 | Record format | `stream_cg.by_channel` and `value_cp` | All eight channel by saturated pairs and all three value bins. Review exact-limit versus clipped data separately. |
| COV-005 | Scan tag | `stream_cg.tag_cp` and `c_wrap` | Observe 0, interior and 255. Check order across 255 to 0 in the same test. |
| COV-006 | Capture policy | `policy_cg` | Cover three threshold ranges, three selection groups, enable states and four interrupt mask encodings. |
| COV-007 | Queue alarms | `buffer_cg` | Hit empty, partial, full and all four watermark by overrun states. No illegal occupancy. |
| COV-008 | Bus protocol | `apb_if` assertions and `c_wait` | No failures across eight protocol checks. At least one wait followed by acceptance. |
| COV-009 | Conversion properties | `a_start`, `a_countdown`, `a_step`, `a_finish`, `a_new_error` and `a_irq` | No failures. Review antecedents with normal, clipped, slow and fast scans. |
| COV-010 | Clear collisions | `c_w1c` and `c_rc` | At least one occurrence each with channel 3 clipping. Verify surviving events by readback. |
| COV-011 | FIFO properties | `a_bounds`, FIFO and loss properties from `a_pop_valid` through `a_loss_clear`, `c_full_exchange` and `c_drop_clear` | Review every FIFO property attempt. Observe both collision covers and no assertion failures. |
| COV-012 | Counter limits | `c_counter_wrap` and `c_loss_limit` | Observe both covers with controlled preload. Retain pre- and post-event APB data. |
| COV-013 | Reset and retention | Directed evidence from TC-002 and TC-017 | Witness warm reset and mid-acquisition abort, post-reset rearm and scratch retention. |
| COV-014 | Prediction | Directed evidence from TC-004 and TC-005 | Compare both raw-write outcomes and the subsequent frontdoor synchronization. |
| COV-015 | Arbitration | Directed evidence from TC-006 through TC-008 and TC-019 | Review both grant orders, child progress, blocked rival and post-release write. |
| COV-016 | Protection | Directed evidence from TC-009, TC-013 and TC-014 | Exercise invalid address, alignment, direction, encoding, active configuration, empty POP and threshold boundaries. |
| COV-017 | HDL access | Directed evidence from TC-011 and TC-020 | Match before and after peek and restored gain. Verify injected counts with bus reads. |
| COV-018 | RTL structure | Xcelium code coverage scoped to `tb_top.dut` and descendants | Target 100% reachable statements and branches. Review every missed expression and toggle. Report raw and adjusted metrics separately. |
| COV-019 | Stress | Seed logs, scoreboard counts and `CAP_COV` | Run both random scenarios at each planned seed. Review actual iteration counts, accepted traffic, error events and buffer activity. |

## Sampling and exclusions

- [Functional coverage](../tb/env/daq_coverage.svh) samples the observed transfer once at APB completion. Rejections enter the bus outcome cross. Only successful accesses sample configuration, status, POP and level bins. HEAD reads never inflate record coverage. Covergroups exist only in the full profile.
- [APB assertions](../tb/interfaces/apb_if.sv) and [bound properties](../tb/interfaces/daq_properties.sv) sample at rising edges with reset disabled. Inspect attempts and antecedent hits for vacuous success. A zero failure count alone cannot establish activity.
- The DUT scope includes `u_fifo`. Exclude the testbench, UVM and vendor code from the RTL denominator. Check constant reserved bits, resetless array contents and unreachable branches individually. No automatic waivers. A legal input excluded by a generator constraint still requires coverage.
- Portable log counters summarize accepted and rejected transfers, mode buckets, pops, clipping, empty errors, drops and flushes. They support debugging. Only a measured full-profile database can supply covergroup and assertion metrics.

## Merge and review

1. Enable `COV=1` on the Xcelium runs. Confirm which coverage types the installed release enabled. Check for per-test database files and verify that the DUT hierarchy and the subscriber covergroups are present.
2. Group passing runs by revision, tool release, UVM library, instrumentation and identical elaboration model. Preserve the run list and raw databases. Load compatible run directories in Cadence IMC. Reject projection errors. Export merged functional, assertion and RTL reports with scope and exclusions visible.
3. Target all required legal functional bins, all named cover witnesses and all directed obligations. Inspect every remaining RTL hole. Record the raw fraction and any separately justified adjustment. Classify holes as missing stimulus, defect, instrumentation gap or unreachable logic.
4. For a waiver, link [waivers.csv](../verification/templates/waivers.csv) to the requirement and coverage IDs. Include proof or alternate evidence, residual risk, reviewer and expiry. Revisit every waiver when the RTL or plan changes. Obtain approval before excluding a bin.
5. Reconcile test evidence with all 22 requirements. Keep original and merged artifacts and the run manifest together. A percentage by itself does not establish functional correctness.
