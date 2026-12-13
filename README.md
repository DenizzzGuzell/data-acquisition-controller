# Data Acquisition Controller

A four-channel sampling peripheral and a SystemVerilog UVM verification environment. Follow a register write from a virtual sequence to APB pins, then see how an independent checker reconstructs the hardware state one clock at a time.

**Start with the arbitration experiment.** Two clients write the same gain register. With FIFO the final value should be 77. With strict priority it should be 11. The stimulus stays the same. Only the sequencer policy changes.

```bash
make xrun TEST=daq_fifo_test   ARGS=+DAQ_TRACE
make xrun TEST=daq_strict_test ARGS=+DAQ_TRACE
```

The example includes synthesizable RTL, an active/passive APB agent, a register model, a virtual sequencer, protocol assertions, functional coverage and eleven UVM scenarios.

## Architecture

```mermaid
flowchart LR
  T[Test and config tree] --> V[Virtual sequencer]
  V --> R[Register model]
  V --> S[APB sequencer]
  R --> A[Adapter] --> S
  S --> D[Driver] --> B[APB interface]
  B <--> H[DAQ controller]
  B --> M[Monitor]
  M -->|Successful transfers| P[Explicit predictor]
  P --> R
  M -->|All transfers| C[Coverage]
  M -->|Every clock| Q[Reference model and scoreboard]
```

The controller samples four 12-bit inputs, multiplies each by an 8-bit gain and clamps each result to 16 bits. Overflow records a channel mask. A sticky interrupt, read-clear error log and write-one-to-clear flags exercise different prediction rules. The [timing contract](docs/register_map.md) defines exactly what happens when a clear and a new event coincide.

## Choose a toolchain

Use GNU Make, Bash and awk from the repository root. No simulator or UVM distribution is vendored.

### Cadence Xcelium

Use a licensed Xcelium installation with `xrun` on PATH. The default profile selects the bundled CDNS-1.2 library and enables HDL access for backdoor tests. Set `XC_UVM` to the UVM 2020 library selector supported by your installation to use the 1800.2 callback signature instead.

```bash
make list
make xrun
make xrun TEST=daq_random_test SEED=83 ITERS=25 ARGS=+DAQ_TRACE
make xrun TEST=daq_backdoor_test
make regress-xrun
```

### Verilator

For a quick start, use a current [Verilator](https://verilator.org/guide/latest/exe_verilator.html) with timing support, GNU Make and a C++ compiler. These two targets have no UVM dependency.

```bash
make lint
make rtl-smoke
```

For the experimental UVM profile, use a recent UVM-capable Verilator, a compatible [Verilator UVM tree](https://github.com/verilator/uvm) based on IEEE 1800.2 and a supported constraint solver such as Z3 on PATH. Point UVM_HOME at the directory containing src. Avoid spaces in the library path.

```bash
export UVM_HOME=/path/to/uvm
make verilator TEST=daq_functional_test JOBS=4
make verilator TEST=daq_lock_test
make regress-verilator
```

The portable build defines DAQ_PORTABLE and UVM_NO_DPI. It retains the scoreboard, explicit prediction and portable coverage counters. It excludes concurrent assertions, covergroups and the backdoor scenario from the regression. Two-state runs cannot establish X propagation behavior. Run `make clean` after replacing the UVM sources in place.

### Static checks and evidence

```bash
# Use an Accellera 2020.3.1 source checkout here.
make static UVM_HOME=/path/to/uvm-core
```

The initial source snapshot was checked with slang 12.2.0 using [Accellera UVM 2020.3.1](https://github.com/accellera-official/uvm-core/tree/2020.3.1), its portable configuration, and UVM 1.2 with DAQ_UVM12. The standalone RTL smoke harness was also elaborated. No simulator runs or coverage numbers are claimed. Xcelium and Verilator command lines still require validation on the target installations.

## Test guide

All UVM tests start with a physical reset, a RAL reset and reset-value checks. The table lists the additional scenario. The default test is daq_functional_test.

| TEST | What to inspect |
| --- | --- |
| daq_functional_test | Four channel results, sticky IRQ, W1C, RC and all 64 RAM words |
| daq_reset_test | Second reset restores registers while preserving scratch memory |
| daq_random_test | Randomized gain, divider, mode, inputs and IRQ enables |
| daq_prediction_test | Explicit predictor observes an independent raw write |
| daq_auto_prediction_test | The same raw write leaves auto prediction stale |
| daq_lock_test | A child uses an ancestor's lock while an unrelated writer waits |
| daq_fifo_test | Early low-priority writer wins the first grant |
| daq_strict_test | Late high-priority writer wins the first grant |
| daq_negative_test | Rejected addresses, encodings and busy-time writes |
| daq_collision_test | W1C and RC on the exact edge of a new overflow |
| daq_backdoor_test | HDL peek, temporary poke and restoration in Xcelium |

Logs are named by test and seed under `build/xrun` or `build/verilator`. A missing report summary or a nonzero UVM error/fatal count fails the target. Use `ARGS="+DAQ_TRACE +UVM_VERBOSITY=UVM_MEDIUM"` to see transfers and DONE callbacks. Use `+DAQ_NO_COV` to omit the coverage subscriber. The default seed is 17 and the random test runs 12 iterations.

## Reading path

1. [Register map and edge timing](docs/register_map.md) and [RTL](rtl/daq_controller.sv)
2. [Configuration and data flow](docs/ral_architecture.md), [environment](tb/env/daq_env.svh) and [scoreboard](tb/env/daq_scoreboard.svh)
3. [Prediction lab](docs/prediction.md), [register block](tb/ral/daq_reg_block.svh) and [adapter](tb/ral/daq_apb_adapter.svh)
4. [Lock ownership and arbitration](docs/sequence_lock.md)
5. [Exercises with answers](docs/exercises.md)

The [package](tb/daq_pkg.sv) gives the class compilation order. The [file list](filelist.f) contains only top-level compilation units. This is a teaching design with one synchronous bus, one clock, no partial writes and reset between transfers.
