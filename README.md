# Data acquisition controller

A single-clock, four-channel SystemVerilog acquisition IP and a UVM verification environment. The 2.0.0 register contract adds an eight-entry capture FIFO, channel selection, a programmable watermark, overrun handling and two diagnostic counters. Each record carries a scan tag, channel, saturation flag and 16-bit result.

**Delivery scope** · RTL, UVM, 20 planned tests, 22 requirements, 19 coverage objectives and blank review forms. Simulation results, measured coverage and release approval are left for the executing team.

## Start here

| Task | Entry point |
| --- | --- |
| Integrate the peripheral | [Ports, block diagram and timing](docs/integration.md) · [Register map](docs/register_map.md) |
| Review the acceptance baseline | [Requirements](docs/requirements.md) · [Test plan](docs/test_plan.md) · [Coverage plan](docs/coverage_plan.md) |
| Trace a requirement to stimulus | [Traceability matrix](verification/traceability.csv) · [Evidence templates](verification/templates) |
| Prepare a run | [CentOS, Windows and WSL2 runbook](docs/runbook.md) · [Linux Makefile](Makefile) · [Windows Makefile](Makefile.windows) |
| Understand the bench | [Config tree and RAL](docs/ral_architecture.md) · [Prediction lab](docs/prediction.md) · [Lock and arbitration](docs/sequence_lock.md) · [Exercises](docs/exercises.md) |

## Inspect the delivery without simulation

```bash
make check-plan
make self-test
make list
make xrun TEST=daq_exchange_test COV=1 DRY_RUN=1
```

On Windows use `mingw32-make -f Makefile.windows check-plan`. Both front ends use Python 3. See the [runbook](docs/runbook.md) for prerequisites, static elaboration, simulator commands, profiles and evidence locations.

## Follow a full-buffer exchange

1. [TC-013](tb/sequences/daq_capture_seq.svh) fills the FIFO with two scans, then enables only channel 0 for recording. A third scan places its first sample on a POP completion edge.
2. The [FIFO](rtl/daq_sample_fifo.sv) returns the old head and writes the new record into the freed slot. LEVEL stays at eight and DROP_COUNT remains zero.
3. The [scoreboard](tb/env/daq_scoreboard.svh) models order with a queue and absolute sample deadlines. The [properties](tb/interfaces/daq_properties.sv) check the exchange and observe a full-buffer collision.
4. The test then collides a W1C acknowledgement with a lost sample, checks five total losses and drains the exact surviving records. See REQ-016, REQ-017 and COV-011.

## Source guide

- [Controller](rtl/daq_controller.sv) and [sample FIFO](rtl/daq_sample_fifo.sv) form the complete design source set.
- [Compilation order](filelist.f), [UVM package](tb/daq_pkg.sv), [top](tb/tb_top.sv) and [environment](tb/env/daq_env.svh) connect the active or passive APB agent, predictor, coverage, scoreboard and virtual sequencer.
- [Register block](tb/ral/daq_reg_block.svh) maps 20 registers and 64 scratch words. [Capture fields](tb/ral/daq_capture_regs.svh) illustrate reusable register declarations and volatile access policies.
- [System scenarios](tb/sequences/daq_system_seq.svh) exercise changing pins, interrupted scans, deterministic timing coverage, randomized draining and locked interrupt service.
- [RTL smoke](sim/rtl_smoke.sv) provides a standalone pin-level check. The full profile uses Cadence Xcelium. The portable Verilator flow excludes the two HDL backdoor cases, covergroups and concurrent assertions.

The original `daq_fifo_test` checks **sequencer arbitration**. Use `daq_capture_test` and `daq_exchange_test` for the **hardware sample FIFO**.
