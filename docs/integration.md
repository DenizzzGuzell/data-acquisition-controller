# DAQ integration notes

## Source set

Compile [daq_sample_fifo.sv](../rtl/daq_sample_fifo.sv) and [daq_controller.sv](../rtl/daq_controller.sv) in SystemVerilog mode. Instantiate `daq_controller`. Do not add the verification-only binding unit to a synthesis project. The default base is `0x40000000`. Reserve a 512-byte aligned window. If relocating, update `DAQ_BASE` in the verification package, the APB known-data assertion boundary and the software address map together.

| Signal | Direction at DUT | Contract |
| --- | --- | --- |
| pclk | Input | Rising-edge clock for bus, sampling and buffer |
| presetn | Input | Active-low asynchronous assertion, release synchronous to pclk |
| psel, penable, pwrite | Input | Dedicated selected setup and access. Assert pwrite for a write |
| paddr, pwdata | Input | 32-bit byte address and full-word write data |
| prdata, pready, pslverr | Output | Sample on selected access completion. Ignore data on error |
| sample_in[0:3] | Input | Four synchronous unsigned 12-bit samples. No valid or ready handshake |
| irq | Output | Active-high level. Route to a level-sensitive interrupt controller |

## Transaction timing

| Rising edge | PSEL | PENABLE | PREADY | Action |
| --- | --- | --- | --- | --- |
| N | 1 | 0 | 0 | Setup address, direction and data |
| N+1 | 1 | 1 | 0 | Hold through the wait |
| N+2 | 1 | 1 | 1 | Complete, sample old read value, apply effects |
| N+3 | 0 or 1 | 0 | 0 | Idle or new setup |

The supplied driver inserts one idle cycle. Consecutive completions in directed collision tests are four edges apart. A new master with no idle cycle needs corresponding changes in collision stimulus.

## Architecture

```mermaid
flowchart LR
    SW[APB master] --> DEC[Decoder and wait state]
    DEC --> CSR[Control and gain]
    CSR --> SEQ[Channel and period counters]
    PINS[Four live inputs] --> MUL[Unsigned multiply and clamp]
    SEQ --> MUL
    MUL --> RES[Result bank and error mask]
    MUL --> REC[Tag and channel selection]
    REC --> FIFO[8 x 32 FIFO]
    DEC --> RAM[64 x 32 scratch]
    FIFO --> MUX[Read mux]
    RES --> MUX
    RAM --> MUX
    MUX --> SW
    FIFO --> IRQ[Masked level interrupt]
    RES --> IRQ
```

The multiply path has no input buffer. Each result and its optional record commit on the same edge. A consumer that requires all samples must schedule draining against the configured sample period and available APB bandwidth. For example, three consecutive four-channel scans without service fill eight entries and discard four. The third scan still completes normally.

## Integration review

- Check that reset release, clock gating and any ADC-domain crossing are handled outside this single-clock block.
- Constrain input-to-register multiplication, FIFO head readout, decode and IRQ paths for the target technology. The design specifies no guaranteed maximum frequency.
- Preserve pre-edge read semantics on same-address FIFO read and write when substituting memory macros. Neither storage array has a data reset. SCRATCH retains data and invalid FIFO entries are hidden by the level logic.
- Confirm bus width, alignment, address decode and masked interrupt routing in the SoC. Partial writes, DMA master hardware, external triggers, continuous sampling and asynchronous sample capture are outside this interface.
- Check [the register map](register_map.md) before software integration. Existing 1.2.3 software should account for the new VERSION value. Capture defaults to off and the earlier CSR offsets remain unchanged.
