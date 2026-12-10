# Architecture

```
        IF                ID                 EX                 MEM               WB
   +---------+      +-----------+      +-------------+      +-----------+     +---------+
   |   PC    |      | decode    |      | forward mux |      | load/store|     | regfile |
   | imem    |----->| imm gen   |----->| ALU, branch |----->| align,    |---->| write   |
   +---------+      | regfile   |      | cmp, jalr   |      | dmem/MMIO |     +---------+
        ^           | BHT read  |      +-------------+      +-----------+          |
        |           +-----------+             |  |                 |               v
        |   id_redirect (JAL, predicted-taken branch)             |          retire trace
        +---------------------------+---------+                   |
        |   ex_redirect (JALR, mispredict)  <-- BHT update        |
        +-----------------------------------------------------------+
   forwarding: EX/MEM -> EX, MEM/WB -> EX, regfile write-through (WB -> ID)
```

## Hazards

| Hazard | Mechanism | Penalty |
|---|---|---|
| RAW, producer 1 ahead (ALU) | forward EX/MEM result into EX | 0 |
| RAW, producer 2 ahead | forward MEM/WB data into EX | 0 |
| RAW, producer 3 ahead | regfile write-through | 0 |
| Load followed by dependent instruction | 1-cycle stall in ID, then MEM/WB forward | 1 |
| JAL | redirect from ID, kill the fetched instruction | 1 |
| Branch predicted taken, correct | redirect from ID | 1 |
| Branch predicted not-taken, correct | none | 0 |
| Branch mispredicted | redirect from EX, flush IF/ID and ID/EX | 2 |
| JALR | redirect from EX | 2 |

Unused source registers and bubbles carry source register 0, so they never trigger forwarding.

## Branch predictor

64 entries of 2-bit saturating counters indexed by `pc[7:2]`, reset to weakly not-taken. Read in ID (the target is `pc + imm`, so no BTB is needed), updated in EX. `BP_EN = 0` gives static not-taken.

## Memory map

| Range | Device |
|---|---|
| `0x0000_0000` | instruction memory (read-only to software, loaded from hex) |
| `0x1000_0000` | data memory (byte-enable stores) |
| `0x2000_0000` | UART TX (write) |
| `0x2000_0004` | status: bit0 tx_ready, bit1 rx_full |
| `0x2000_0008` | UART RX data (read clears rx_full) |
| `0x2000_000C` | GPIO out [7:0] |
| `0x2000_0010` | GPIO in [7:0] |
| `0x2000_0014` | free-running cycle counter |
| `0x2000_001C` | exit: any write halts the simulation and records the value |

## ISA support and deviations

- RV32I user-level integer instructions. FENCE, ECALL, EBREAK and CSR instructions are treated as no-ops. There are no interrupts, no M/C extensions, and no privilege modes.
- Misaligned loads and stores are not supported; the golden model rejects them and the tests never generate them.
- Harvard memories: software cannot read the instruction memory. Constants live in the data memory.
- Memories use asynchronous reads, so they map to LUT RAM. A block-RAM variant would need synchronous reads and one more pipeline adjustment.

## Retire trace

Every retired instruction is printed as `pc instr rd data` (plus `ST addr data strobe` for stores). The Python ISS prints the same format, and the runner compares the two line by line.
