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

## Inside the control unit

The [controller](rtl/controller.vhd) is a state machine that raises these signals. A signal that is not listed keeps its default (0, or PASS for `alu_op`), so no output is ever undefined.

| State | Instruction | Signals | Effect on the clock edge |
| --- | --- | --- | --- |
| FETCH | all | `ir_load` `pc_inc` | IR ← ROM[PC], PC ← PC + 1 |
| DECODE | all | none | the RAM reads M[IR(7:0)] |
| EXECUTE | `LOAD` `ADD` `SUB` `AND` | `ac_load`, `alu_op` = `11` `00` `01` `10` | AC, Z and C ← ALU result |
| EXECUTE | `STORE` | `ram_we` | M[IR(7:0)] ← AC |
| EXECUTE | `JMP` | `pc_load` | PC ← IR(7:0) |
| EXECUTE | `JZ` | `pc_load` = Z | PC ← IR(7:0) only when Z = 1 |
| EXECUTE | `HLT` | none | next state is HALT |
| HALT | | `halt` | nothing changes until reset |

**Arithmetic.** The [ALU](rtl/alu8.vhd) works with 9 bits, so bit 8 is the carry:

- `ADD`: {C, y} = a + b
- `SUB`: {C, y} = a + not b + 1, so C = 1 means a ≥ b and C = 0 means a borrow
- Z = 1 when the 8-bit result is zero

```vhdl
when "01" =>                                    -- SUB = a + not b + 1
  sum := unsigned('0' & a) + unsigned('0' & (not b)) + 1;
  r   := std_logic_vector(sum(7 downto 0));
  c   := sum(8);
```

**Timing.** An instruction takes 3 clock cycles, so a program of n instructions halts after 3n + 1 cycles.

<details>
<summary>The test program, 19 instructions</summary>

```text
Addr  Word  Instruction   Result
00    0F0   LOAD  F0      AC = 10
01    110   STORE 10      M[10] = 10
02    0F1   LOAD  F1      AC = 20
03    111   STORE 11      M[11] = 20
04    0F2   LOAD  F2      AC = 30
05    112   STORE 12      M[12] = 30
06    0F3   LOAD  F3      AC = 40
07    113   STORE 13      M[13] = 40
08    0F4   LOAD  F4      AC = 50
09    114   STORE 14      M[14] = 50
0A    010   LOAD  10      AC = 10
0B    211   ADD   11      AC = 30
0C    212   ADD   12      AC = 60
0D    213   ADD   13      AC = 100
0E    214   ADD   14      AC = 150
0F    120   STORE 20      M[20] = 150
10    3F5   SUB   F5      AC = 150 - 25 = 125
11    121   STORE 21      M[21] = 125
12    700   HLT           3 x 19 + 1 = 58 cycles
```

There is no instruction that loads a constant, so the program reads its data from a table that the RAM holds at power-up (F0 to F5).

</details>

## Size and speed on an FPGA

[`synth/ice40.sh`](synth/ice40.sh) turns the design into a real circuit for a small, low-cost FPGA with the open-source tools GHDL, Yosys and nextpnr:

| Lattice iCE40 HX1K | Used |
| --- | --- |
| Logic cells | 147 of 1,280 (11%) |
| Block RAMs | 2 of 16: one for the data RAM, one for the ROM with the instruction register |
| Maximum clock | about 100 MHz, or 33 million instructions per second |

These are results after placement and routing, not measurements on a board.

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
synth/ script for the FPGA size and speed
docs/  waveforms and test log
```

To run your own program, edit the ROM table in `rtl/rom_256x12.vhd`.

---

Designed by [Fawaz Saeed Al Munashit](https://github.com/fawaz-almunashit) for the Digital Systems Design course, Taif University, 2026.
