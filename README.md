# rv32i-5stage-core

A 5-stage pipelined RV32I core in SystemVerilog with data forwarding, load-use stalls, a 2-bit branch predictor, a small SoC (UART, GPIO, timer), and a verification flow built around a Python golden model.

[![ci](https://github.com/<user>/rv32i-5stage-core/actions/workflows/ci.yml/badge.svg)](https://github.com/<user>/rv32i-5stage-core/actions)

## Results

| Check | Result |
|---|---|
| Regression | 138 / 138 tests pass, with the predictor on and off |
| Test mix | 28 directed (hazards, branches, jumps, memory, x0, ALU tables), 100 random programs, 3 benchmarks, 3 assembly demos, 4 C programs |
| Golden-model comparison | every retired instruction (pc, instruction, register write, store) compared with a Python ISS |
| Mutation check | 19 / 19 injected RTL bugs caught |
| Assertions | 12 SVA properties (pipeline control and x0), silent across all runs |
| Code coverage (Verilator, merged) | 95.0 % (457 / 478 points); the core logic is fully covered, the gaps are an unreachable ALU `default` and declaration lines |
| Yosys estimate, Xilinx-7 | core 1367 LUT / 523 FF; FPGA top 1375 LUT / 491 FF (instruction ROM maps to LUTs) |
| Vivado Fmax / utilisation | not run yet: run `fpga/ooc_core.tcl` and `fpga/build_board.tcl` |

Branch predictor effect (measured in simulation):

| Benchmark | Cycles, no predictor | Cycles, 2-bit predictor | CPI |
|---|---|---|---|
| fib | 309 | 284 | 1.246 -> 1.145 |
| bubble sort | 14,827 | 13,711 | 1.458 -> 1.348 |
| collatz | 15,822 | 15,683 | 1.350 -> 1.338 |

## Run

```
make test        # build both configurations and run everything
make perf        # CPI table
make cov         # merged code coverage
make synth       # Yosys estimate
make mutation    # inject bugs, confirm the tests fail (slow; use: python3 scripts/mutation_check.py 0 3)
```

Needs Verilator 5.x, Yosys, Python 3 and `gcc-riscv64-unknown-elf` (the C tests are skipped if it is missing).

## How it is verified

1. `tools/rvasm.py` assembles test programs. Its output was cross-checked against GNU `as`.
2. `tools/rviss.py` runs the same program and writes the expected retire trace.
3. The testbench runs the RTL and writes its own retire trace.
4. `tools/run_tests.py` diffs the two traces and checks exit codes and UART output.

Random programs (`tools/randgen.py`) are biased toward hazards: a small pool of hot registers, load-use pairs, forward branches, JALR through computed targets, and counted loops that train the predictor. Directed tests are self-checking. C programs are compiled with the RISC-V GCC and compared the same way.

Bugs found by this flow while building it: an assembler sizing bug for `li` with forward labels, and spurious forwarding selects for unused operands and bubbles (caught by an assertion).

## FPGA

```
vivado -mode batch -source fpga/build_board.tcl -tclargs basys3      # or nexys_a7
```

The demo (`sw/asm/demo_fpga.s`, loaded from `sw/hello.hex`) prints a banner over UART, copies the switches to the LEDs, and echoes received characters. The FPGA top uses 4 KB memories. Check the pin numbers in the XDC files against your board manual. Not yet run on hardware.

## Layout

```
rtl/       core, SoC, UART blocks (from sv-verified-ip)
sva/       assertion modules, attached with bind
tb/        top-level testbench
tools/     assembler, ISS, random generator, test runner, C build
tests/     directed tests and ALU table generator
sw/        demo and benchmark programs, C programs, linker script
fpga/      constraints and Vivado scripts
docs/      architecture, hazard table, memory map
scripts/   build, lint, synthesis check, mutation check
```

See `docs/architecture.md` for the pipeline diagram, hazard table, memory map and ISA deviations.

## Limits

- Verified in simulation only. The official `riscv-arch-test` suite and formal verification (`riscv-formal`) have not been run.
- No CSRs, interrupts, M or C extensions; misaligned accesses are unsupported.
- Yosys numbers are estimates. Timing closure and Fmax are untested.
- Programs that poll UART status or the cycle counter cannot be compared against the ISS, so those are checked by exit code and UART output only.
- The mutation check proves the tests catch 19 specific bugs, not that no bug remains.
