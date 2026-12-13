# Follow one transfer through the testbench

## Configuration tree

```text
tb_top.bus -> config_db(virtual apb_if) at uvm_test_top
  daq_base_test.cfg                         daq_config
    +-- bus                                 apb_config
    |    +-- vif, activity, arbitration, timeout_cycles, trace
    +-- checks                              daq_check_config
    |    +-- scoreboard, coverage, check_irq, expected_waits
    +-- auto_predict, iterations, poll_limit
  uvm_test_top.env
    +-- agent.cfg = cfg.bus
    |    +-- monitor, sequencer, driver
    +-- scoreboard.cfg = cfg.checks
    +-- cov
    +-- vsqr -> cfg, ral, physical bus sequencer
    +-- predictor (explicit mode only)
```

The top publishes only the interface. The test builds one configuration object and calls the derived test's `configure_test()` before creating the environment. The environment passes subtrees to named children. The only wildcard is scoped under the APB agent. Components share the same handles. Treat them as immutable after build. For example, changing the enum after build does not call `set_arbitration()` again.

The active agent owns one physical sequencer. A passive instance still publishes observations, but needs an external master and explicit prediction. The supplied stimulus tests require active mode.

## A write to channel 2

1. `wr(ral.gain[2],30)` supplies `this` for the RAL parent. The virtual sequencer coordinates access and has no physical driver.
2. The map resolves offset 0x28, adds the base and hands a bus operation to the adapter.
3. The adapter creates an APB item. The physical sequencer arbitrates it. The driver drives setup on a falling edge, then asserts PENABLE on the next falling edge.
4. The monitor publishes exactly once at a rising edge where PSEL, PENABLE and PREADY are high. It copies pre-edge read data. The reference checker also sees every idle and wait cycle.
5. The driver releases the bus on the following falling edge and calls `item_done()`. The request carries the response, so `provides_responses` is zero. The monitor has already delivered its prediction.

## Three observation streams

| Port | Subscriber | Data |
| --- | --- | --- |
| monitor.ap | daq_coverage | All completed accesses, including errors |
| monitor.accepted | uvm_reg_predictor | Successful transfers only |
| monitor.cycles | daq_scoreboard | Reset, IRQ, sample inputs and an optional transfer every clock |

The scoreboard tracks absolute deadlines while the RTL uses a countdown. It compares IRQ and read data before applying the current transfer. Then it samples a channel if the deadline has arrived. It remembers which scratch words have been initialized across resets. Its expected state is independent of RAL and actual PSLVERR.

The top-level watchdog catches deadlocks with no grants. The driver separately bounds wait states. Polling has a third limit. The slowest profile takes 2040 clocks for a scan. With this driver a read completes every four clocks, so 550 polls leave margin.

## Extending the model

For a new register, update the RTL decoder, add a field model and map entry, extend the independent scoreboard decoder, then add a test with a known expected value. Keep the declaration before its users in [daq_pkg.sv](../tb/daq_pkg.sv). Check rejected writes with a raw access because register access policies can mask the behavior you want to test.

The reset test skips ERR_LOG, STATUS, POP and COMMAND during generic mirror checks. It reads ERR_LOG and STATUS explicitly and checks the empty queue via HEAD and CAP_STATUS. POP consumes data and fails on empty. COMMAND has no read path. Avoid indiscriminate bit-bash on CTRL, where toggling a bit can start the device.

## Capture extensions

The [capture registers](../tb/ral/daq_capture_regs.svh) reuse a field creation macro. `DAQ_FIELD(threshold,4,4,"RW",0,4,1)` creates a four-bit threshold at bit 4 with reset value four, software write access and randomization enabled. Volatile fields use explicit read comparisons. A generic RAL read of POP changes hardware state. A mirror of the last word cannot predict the next record.

The independent queue stores words on absolute sample deadlines. It compares reads before applying the associated POP or clear. Only then does it enqueue a new record. This order allows a pop while full to release one slot. The ring in [RTL](../rtl/daq_sample_fifo.sv) uses separate pointers and a level count. Agreement between these two representations is checked through bus activity.

The virtual sequencer also has a typed `preload_ap` analysis port. Only TC-020 uses it to announce two intended counter deposits to the reference model. The subscriber rejects preloads during a scan or with pending data. Frontdoor checks immediately validate each deposited value. All ordinary tests derive expected DUT state from pins alone.
