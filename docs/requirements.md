# DAQ-REQ | Product and verification requirements

**Interface baseline 2.0.0** · 32-bit peripheral · single clock domain

The [register contract](register_map.md) defines fields, reset values, side effects and timing. REQ-001 through REQ-019 describe the IP. REQ-020 through REQ-022 specify the verification environment. The [traceability matrix](../verification/traceability.csv) associates tests and coverage objectives with these IDs. Record observations in a copy of the [requirement review form](../verification/templates/requirements_results.csv).

## Operating assumptions

The master holds setup and access signals stable, provides full words and waits for completion. Reset assertion may interrupt acquisition with the bus idle. Deassert reset synchronously with respect to PCLK. Pin samples meet synchronous setup and hold requirements. The APB connection is dedicated to one slave in this bench. The integrator supplies address selection, clock quality and synchronization of external sources.

| ID | Function | Required behavior | Evidence method |
| --- | --- | --- | --- |
| REQ-001 | Interface | The peripheral shall complete each selected 32-bit word transfer after one access wait cycle. Read data shall reflect pre-edge state. | APB assertions and wait counter |
| REQ-002 | Protection | Unaligned and unmapped accesses, writes to read-only ports and reads of the command port shall raise PSLVERR without software side effects. | Raw APB response and reference state |
| REQ-003 | Reset | Active-low asynchronous reset shall abort the scan, clear valid entries, results, IRQ sources, counters and error state, and restore documented configuration defaults. | Reset sequence, register readback and IRQ model |
| REQ-004 | Memory | The 64-word scratch memory shall retain written locations across reset. Unwritten locations have unspecified data. | Index scoreboard and descending readback |
| REQ-005 | Start | Only an accepted ENABLE rising transition shall start a single four-channel scan. Software shall rearm by lowering ENABLE. | Count and status readback |
| REQ-006 | Timing | The sampler shall acquire channels 0 through 3 at successive periods D, 2D or ceil(D/2) for modes 0, 1 or 2. Legal D spans 1 through 255. | Absolute-deadline model and countdown assertions |
| REQ-007 | Configuration | CTRL shall reject mode 3 and divisor 0. CTRL and GAIN writes shall fail throughout BUSY, including the final sample edge. | Decode oracle and readback |
| REQ-008 | Arithmetic | The unsigned 12 by 8 product shall use the live pin at each sampling edge. Values greater than 65535 shall clamp. An exact 65535 shall remain unflagged. | Pin monitor, RESULT, FIFO flag and ERR_LOG |
| REQ-009 | Completion | The final sample shall clear BUSY and set sticky DONE. A clipped sample shall set sticky OVERFLOW and the corresponding ERR_LOG channel bit. | STATUS and RC readback |
| REQ-010 | Side effects | Writing ones to STATUS flags shall clear only selected flags. Reading ERR_LOG shall return the old mask and clear it. New events shall dominate simultaneous clears. | Collision sequence and event assertions |
| REQ-011 | Interrupt | IRQ shall equal the OR of individually masked DONE, OVERFLOW, watermark and overrun conditions at each sampled clock. | Continuous comparison against reference model |
| REQ-012 | Identity | VERSION shall return 0x00020000. Reserved bits shall read zero and ignore writes in writable registers. | Reset, masked write and illegal-write checks |
| REQ-013 | Capture policy | CAP_CFG shall accept thresholds 1 through 8 only. Changes and flush commands shall be rejected during BUSY. A cleared capture enable or channel bit shall suppress enqueue only. | Policy readback, queue model and results |
| REQ-014 | Record | Each selected sample shall enqueue data, channel, clipping flag and low eight bits of the pre-completion scan count in acquisition order. | HEAD and POP readback |
| REQ-015 | Read ports | HEAD shall return zero when empty and never consume. POP shall consume the old head once, or return PSLVERR on empty, including a concurrent first push. | Response checks and queue accounting |
| REQ-016 | Capacity | An eight-entry full buffer shall retain old entries on a new push unless a simultaneous successful pop frees a slot. A full exchange shall preserve occupancy and order. | Directed ring wrap and full exchange |
| REQ-017 | Notification | Watermark shall equal level at or above threshold, including when capture is disabled. Overrun shall be sticky W1C with loss taking priority. | Level, masking and loss-clear checks |
| REQ-018 | Counters | Every completed scan shall increment SCAN_COUNT modulo 2^32. Each dropped record shall increment DROP_COUNT with saturation at 0xffffffff. | Directed rollover, preloaded limits and reference counters |
| REQ-019 | Flush | Idle COMMAND bit 0 shall invalidate the FIFO only. Zero shall have no effect. Overrun and diagnostic counters shall survive a flush. | Readback and alarm checks |
| REQ-020 | RAL integration | The environment shall use exactly one frontdoor prediction path. Explicit prediction shall observe successful raw transfers. Auto prediction shall not track an independent raw write. | Desired and mirrored value comparisons |
| REQ-021 | Concurrency | The sequencer shall honor FIFO and strict-priority policies under simultaneous eligibility. A lock shall admit descendants and block unrelated clients until release. | Order, block status, protected reads and final data |
| REQ-022 | HDL access | The full verification profile shall support side-effect-free ERR_LOG peek, gain deposit and restore, and controlled diagnostic counter initialization. | Backdoor checks followed by frontdoor verification |

## Change control

Identify a baseline by Git SHA, IP VERSION and tool configuration. Preserve requirement identifiers across edits. Record a new ID when splitting a behavior. Update the contract, RTL, RAL, reference model, tests, coverage and evidence forms together. Review impacted tests and invalidate obsolete evidence before approval.

The delivery covers digital functional behavior. Analog conversion accuracy, CDC sign-off, physical memory inference, timing closure, power, safety certification, security qualification and bus behavior during active-transfer reset require separate integration work.
