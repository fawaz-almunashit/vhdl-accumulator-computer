#!/usr/bin/env bash
# Synthesize the computer for a small FPGA (Lattice iCE40 HX1K) and report its
# size and maximum clock speed. Uses only free tools:
# sudo apt-get install ghdl yosys nextpnr-ice40
set -euo pipefail
cd "$(dirname "$0")/.."

BUILD=synth/build
RTL=(cpu_pkg rom_256x12 ram_256x8 alu8 ac_reg pc ir controller computer_top)
mkdir -p "$BUILD"

# VHDL -> Verilog netlist -> iCE40 cells -> placed and routed design
for unit in "${RTL[@]}"; do ghdl -a --std=93c --workdir="$BUILD" "rtl/$unit.vhd"; done
ghdl --synth --std=93c --workdir="$BUILD" --out=verilog computer_top > "$BUILD/top.v" 2> "$BUILD/ghdl.log"
yosys -q -p "read_verilog $BUILD/top.v; synth_ice40 -top computer_top -json $BUILD/top.json"
nextpnr-ice40 --hx1k --package tq144 --freq 90 --json "$BUILD/top.json" --asc "$BUILD/top.asc" \
  --pcf-allow-unconstrained > "$BUILD/nextpnr.log" 2>&1 || { tail "$BUILD/nextpnr.log"; exit 1; }

grep -E "ICESTORM_(LC|RAM): " "$BUILD/nextpnr.log" | head -2 | sed 's/^Info:[[:space:]]*//'
grep "Max frequency" "$BUILD/nextpnr.log" | tail -1 | sed "s/^Info: //; s/ 'clk[^']*'//"
