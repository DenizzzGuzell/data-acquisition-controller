# Register and timing contract

All addresses are byte offsets from `0x4000_0000`. Each transfer carries a full 32-bit word. The map is little-endian. The APB slave inserts exactly one wait cycle. It has no byte strobes. Reserved bits read as zero and ignore writes.

| Offset | Register | Fields | Reset |
| --- | --- | --- | --- |
| 0x00 | CTRL | [0] ENABLE, [2:1] MODE, [15:8] SAMPLE_DIV, all RW | 0x100 |
| 0x04 | STATUS | [0] BUSY RO, [1] DONE W1C, [2] OVERFLOW W1C | 0 |
| 0x08 | IRQ_EN | [0] DONE_EN, [1] OVERFLOW_EN, both RW | 0 |
| 0x0C | ERR_LOG | [7:0] ERROR_CODE RC, bits 3 through 0 identify overflowing channels | 0 |
| 0x10 | VERSION | [23:16] MAJOR, [15:8] MINOR, [7:0] PATCH, all RO | 0x20000 |
| 0x20 + 4i | GAIN[i] | [7:0] unsigned multiplier, RW | 16 |
| 0x40 + 4i | RESULT[i] | [15:0] saturated sample, RO | 0 |
| 0x50 | CAP_CFG | [11:8] CHANNELS, [7:4] THRESHOLD, [2] OVERRUN_IE, [1] WATERMARK_IE, [0] CAPTURE_EN, RW | 0xF40 |
| 0x54 | CAP_STATUS | [5] OVERRUN W1C, [4] WATERMARK RO, [3:0] LEVEL RO | 0 |
| 0x58 | POP | 32-bit record, RO with consume side effect | Empty, read fails |
| 0x5C | HEAD | 32-bit record, RO without consume | 0 |
| 0x60 | SCAN_COUNT | completed scans, RO, modulo 2^32 | 0 |
| 0x64 | COMMAND | [0] FLUSH, WO pulse | No stored value |
| 0x68 | DROP_COUNT | lost records, RO, saturates at 0xFFFFFFFF | 0 |
| 0x100 + 4j | SCRATCH_MEM[j] | 32-bit software scratchpad, RW | Uninitialized, retained on reset |

Channels use indices 0 through 3. Scratch indices run from 0 through 63. A RAL memory access takes an **element index**. For example, index 5 maps to `0x4000_0114`.

## Running one scan

1. While idle, write the four gains and interrupt mask. Clear any stale status flags with a write of 6 to STATUS.
2. Program CTRL with a nonzero divisor. An accepted change of ENABLE from zero to one starts the scan. The start edge is cycle zero.
3. Read STATUS until DONE is set and BUSY is clear. Read the results. Each channel keeps its last sample until its next sampling edge.
4. Read ERR_LOG once to capture and clear its mask. Write a 1 to each STATUS flag to acknowledge it. STATUS and ERR_LOG are independent.
5. Lower ENABLE before starting another scan. Leaving it high does not retrigger.

| MODE | Period P in clocks for divisor D | Constrained-random profile |
| --- | --- | --- |
| 0 | D | 1 to 255 |
| 1 | 2D | 64 to 255 |
| 2 | ceil(D / 2) | 1 to 16 |
| 3 | Rejected | Excluded |

The profiles deliberately narrow the legal hardware space. All three valid modes accept D from 1 through 255. A zero gain is legal in hardware. The gain generator chooses 1 to 200.

Channel i samples the live 12-bit input at edge `(i + 1) * P`. Multiply it by its unsigned gain. Products above 65535 saturate to 65535, set OVERFLOW and record the channel in ERR_LOG. The last sample sets DONE and clears BUSY. Flags remain set until acknowledged or reset.

For CTRL = `0x805`, P = 4. Inputs [1, 2, 3, 4095] and gains [10, 20, 30, 40] give results [10, 40, 90, 65535] at edges 4, 8, 12 and 16. After edge 16, STATUS = 6 and ERR_LOG = 8. With both interrupts enabled, writing 2 to STATUS leaves IRQ high until software also clears OVERFLOW.

## Simultaneous events

Reads return pre-edge state. Bus side effects apply first, then new hardware events. A clear on the last sample edge cannot lose a newly set flag. An ERR_LOG read on an overflowing edge returns the old mask and the new channel remains pending. IRQ is a level output. Its four independently masked sources are DONE, OVERFLOW, WATERMARK and OVERRUN. Clearing a source does not suppress other pending sources.

## Buffered acquisition

`CAP_CFG=0xF47` selects all four channels with threshold four, capture on and both buffer interrupts enabled. Capture is optional. It never changes scan timing, individual results or scan counting. Channel bit i selects record i. Thresholds 1 through 8 are legal. The watermark is live whenever LEVEL >= THRESHOLD, even if capture is later disabled.

| Record bits | Meaning |
| --- | --- |
| 31:24 | Low eight bits of SCAN_COUNT before this scan completes |
| 23:19 | Zero |
| 18 | Product exceeded 65535 |
| 17:16 | Channel 0 to 3 |
| 15:0 | Saturated sample |

The first scan uses tag zero. The tag wraps every 256 scans including unbuffered scans. With tag 5 and channel 3 clipped the word is `0x0507FFFF`. A valid record can equal zero. Use LEVEL to distinguish that case from an empty HEAD.

1. Read HEAD as often as needed. A successful POP consumes exactly the old head. Do not perform field reads or generic register walks on POP.
2. If full, a coincident POP makes space for the new record. Without a POP, the newest record is lost, OVERRUN sets and DROP_COUNT increases until saturated. An empty POP fails even when a sample arrives on the same edge. The incoming sample remains queued.
3. Write 0x20 to CAP_STATUS to clear OVERRUN. A coincident loss takes priority. Drain below threshold to clear WATERMARK or mask its interrupt when idle.
4. To discard all records, write 1 to COMMAND while idle. Writing zero is a no-op. Flush preserves both counters, status flags and the acquisition results. The controller never exposes invalid FIFO storage.

SCAN_COUNT wraps at 32 bits. DROP_COUNT is cumulative until reset. An interrupt handler should log CAP_STATUS and DROP_COUNT before acknowledging OVERRUN. Poll or drain any records below the watermark before assuming the queue is empty.

## Rejected transfers

Unmapped or unaligned addresses, writes to VERSION, ERR_LOG or RESULT, invalid CTRL encodings and writes to CTRL or GAIN while busy produce PSLVERR. CAP_CFG rejects a zero or out-of-range threshold. CAP_CFG and COMMAND reject all writes while BUSY. Reads of COMMAND, empty POP reads and writes to read-only capture ports also fail. There is no software side effect. A normal sample may still occur on that edge. Reads from unwritten scratch locations have unspecified data. Reset during an active transfer is outside this driver's contract.
