#!/usr/bin/env bash
# Compile the design with GHDL and run every self-checking testbench.
# Exits with an error if any test case fails.
set -euo pipefail
cd "$(dirname "$0")/.."

BUILD=sim/build
GHDL_FLAGS=(--std=93c --workdir="$BUILD")
RTL=(cpu_pkg rom_256x12 ram_256x8 alu8 ac_reg pc ir controller computer_top)
TB=(tb_memory tb_alu8 tb_computer)

mkdir -p "$BUILD"
for unit in "${RTL[@]}"; do ghdl -a "${GHDL_FLAGS[@]}" "rtl/$unit.vhd"; done
for unit in "${TB[@]}"; do ghdl -a "${GHDL_FLAGS[@]}" "tb/$unit.vhd"; done

for unit in "${TB[@]}"; do
  ghdl -e "${GHDL_FLAGS[@]}" -o "$BUILD/$unit" "$unit"
  ghdl -r "${GHDL_FLAGS[@]}" "$unit" --assert-level=error | tee "$BUILD/$unit.log"
  grep -q "ALL TESTS PASSED" "$BUILD/$unit.log"
done

echo "All testbenches passed."
