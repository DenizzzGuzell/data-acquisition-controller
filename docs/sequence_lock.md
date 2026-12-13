# Lock ownership and arbitration

## Three meanings of parent

| Call | Role |
| --- | --- |
| `my_seq::type_id::create("s", test_component)` | Supplies factory context for instance overrides |
| `child.start(p_sequencer, this)` | Establishes the running parent sequence |
| `rg.write(st, data, UVM_FRONTDOOR, map, this)` | Carries that sequence context into the RAL bus operation |

The sequence constructor only takes a name. A running sequence can still have ancestors. Here the parent runs on a virtual sequencer and explicitly locks the physical APB sequencer. RAL selects the physical bus through the map.

## The lock experiment

Read [daq_lock_example_seq.svh](../tb/sequences/daq_lock_example_seq.svh). The parent takes a lock on the APB sequencer and starts two threads.

* The unrelated writer starts with a null parent and priority 500. It waits.
* The child inherits the running parent and writes 42 to GAIN[1]. It reads 42 back and returns. The parent releases the lock.

The unrelated writer then writes 99. Only after both threads finish does the parent check 99. The final grab restores 16. A grab jumps ahead of waiting arbitration requests. It cannot interrupt an in-flight transfer or override an incompatible granted lock.

Two small edits would cause a deadlock. Omitting the parent from the child start removes the ancestry the physical sequencer needs. Moving unlock past join makes the parent wait for a writer that cannot run until the parent unlocks. The watchdog bounds both failures. Keep those edits out of normal regressions.

## The arbitration experiment

Read [daq_arbitration_seq.svh](../tb/sequences/daq_arbitration_seq.svh). Both contenders are unrelated to the staging lock owner. One enters first at priority 10 and the other enters later at priority 200. Both are waiting before the lock is released. Each writes a different value exactly once. There is one outstanding transfer, so completion order matches grant order.

| Policy | First write | Second write | Expected GAIN[0] |
| --- | --- | --- | --- |
| UVM_SEQ_ARB_FIFO | 11 | 77 | 77 |
| UVM_SEQ_ARB_STRICT_FIFO | 77 | 11 | 11 |

Compare the ORDER log line and the final frontdoor read. Without staging, the first request might already be at the driver before the high-priority client becomes eligible. Such a run cannot distinguish the policies.

The test uses the sequencer's public API. See Accellera's [sequence start](https://github.com/accellera-official/uvm-core/blob/2020.3.1/src/seq/uvm_sequence_base.svh) and [sequencer arbitration](https://github.com/accellera-official/uvm-core/blob/2020.3.1/src/seq/uvm_sequencer_base.svh).
