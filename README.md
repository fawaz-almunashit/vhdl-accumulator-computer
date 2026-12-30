# 8-Bit Accumulator Computer in VHDL

[![Simulation](https://github.com/fawaz-almunashit/vhdl-accumulator-computer/actions/workflows/simulation.yml/badge.svg)](https://github.com/fawaz-almunashit/vhdl-accumulator-computer/actions/workflows/simulation.yml)

A small working computer designed from its registers up: program counter, instruction ROM, instruction register, control unit, ALU, accumulator and RAM. It fetches, decodes and executes 12-bit instructions, and three self-checking testbenches verify it with 36 test cases.

![Simulation waveform](docs/waveform-overview.png)

*ModelSim: the program runs and halts with 125 in the accumulator. One RAM value is then changed from 50 to 60, and the second run halts with 135.*

## Architecture

```mermaid
%%{init: {"flowchart": {"rankSpacing": 32, "nodeSpacing": 32, "padding": 10}}}%%
flowchart TD
    PC[Program counter<br>8 bits] -->|address| ROM[Instruction ROM<br>256 × 12]
    ROM --> IR[Instruction register<br>12 bits]
    IR -->|opcode| CU[Control unit<br>FSM]
    IR -->|address| RAM[Data RAM<br>256 × 8]
    RAM --> ALU[ALU<br>ADD, SUB, AND, PASS]
    ALU --> AC[Accumulator<br>and flags Z, C]
    AC -->|store| RAM
    IR -->|jump| PC
```

- The ALU combines the accumulator with the RAM output. The control unit reads the Z flag to decide a `JZ`.
- One clock and one synchronous, active-high reset drive every register.
- Each instruction takes three cycles: **FETCH**, **DECODE**, **EXECUTE**. `HLT` leads to a fourth state, **HALT**, that only a reset can leave.
- The RAM reads and writes on the clock edge. A read during a write returns the old value, which matches the "old data" mode of a Cyclone IV M9K block.
- Every unused ROM word holds `HLT`, so a runaway program counter stops the machine.

## Instruction set

Bits 11 to 8 hold the opcode and bits 7 to 0 hold a RAM or jump address.

| Opcode | Instruction | Operation |
| --- | --- | --- |
| `0000` | `LOAD addr` | AC ← M[addr] |
| `0001` | `STORE addr` | M[addr] ← AC |
| `0010` | `ADD addr` | AC ← AC + M[addr] |
| `0011` | `SUB addr` | AC ← AC − M[addr] |
| `0100` | `AND addr` | AC ← AC and M[addr] |
| `0101` | `JMP addr` | PC ← addr |
| `0110` | `JZ addr` | PC ← addr when AC = 0 |
| `0111` | `HLT` | Stop |
| `1xxx` | `NOP` | No operation |

## Test results

| Testbench | What it checks | Result |
| --- | --- | --- |
| `tb_memory` | RAM writes and reads, read-during-write, ROM contents | 12 of 12 |
| `tb_alu8` | All 65,536 operand pairs for each ALU operation, flags, accumulator reset and hold | 8 of 8 |
| `tb_computer` | Test program, in-system memory edit and re-run, instruction coverage | 16 of 16 |

The test program stores 10, 20, 30, 40 and 50, adds them (150), subtracts 25 and halts with 125 after 58 clock cycles. The full log of the ModelSim run is in [`docs/modelsim-results.txt`](docs/modelsim-results.txt).

## Run it

With [GHDL](https://github.com/ghdl/ghdl), which is free and runs on Linux, macOS and Windows:

```bash
git clone https://github.com/fawaz-almunashit/vhdl-accumulator-computer.git
cd vhdl-accumulator-computer
./sim/run_ghdl.sh
```

With ModelSim:

```bash
cd sim
vsim -c -do run.do     # run all tests
vsim -do wave.do       # open the waveform view
```

## Files

```text
rtl/   design: one file for each block, plus computer_top.vhd
tb/    self-checking testbenches
sim/   scripts for GHDL and ModelSim
docs/  waveforms and test log
```

To run your own program, edit the ROM table in `rtl/rom_256x12.vhd`.

---

Designed by [Fawaz Saeed Al Munashit](https://github.com/fawaz-almunashit) for the Digital Systems Design course, Taif University, 2026.
