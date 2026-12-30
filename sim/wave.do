################################################################################
#  wave.do  -  waveform view of tb_computer (ModelSim GUI)
#
#  Usage: in the ModelSim GUI, change to the sim folder, then type  do wave.do
#  Shows PC, IR, AC, controller state and halt (plus flags and the RAM port)
#  for the test program, the in-system memory edit and the re-run.
################################################################################
if {![file exists work]} { vlib work }
vmap work work
foreach f {cpu_pkg rom_256x12 ram_256x8 alu8 ac_reg pc ir controller computer_top} {
  vcom -93 -quiet -work work ../rtl/$f.vhd
}
vcom -93 -quiet -work work ../tb/tb_computer.vhd

vsim -voptargs=+acc work.tb_computer

add wave -noupdate -divider {Computer (required test program)}
add wave -noupdate -label clk                         /tb_computer/clk
add wave -noupdate -label rst                         /tb_computer/rst
add wave -noupdate -label state                       /tb_computer/dut/u_ctrl/state
add wave -noupdate -label PC    -radix hexadecimal    /tb_computer/pc_out
add wave -noupdate -label IR    -radix hexadecimal    /tb_computer/dut/ir_q
add wave -noupdate -label AC    -radix unsigned       /tb_computer/ac_out
add wave -noupdate -label Z                           /tb_computer/dut/z_flag
add wave -noupdate -label C                           /tb_computer/dut/c_flag
add wave -noupdate -label halt                        /tb_computer/halt
add wave -noupdate -divider {RAM port}
add wave -noupdate -label ram_we                      /tb_computer/dut/ram_we
add wave -noupdate -label ram_addr -radix hexadecimal /tb_computer/dut/ram_addr
add wave -noupdate -label ram_din  -radix unsigned    /tb_computer/dut/ram_din
add wave -noupdate -label ram_dout -radix unsigned    /tb_computer/dut/ram_dout
add wave -noupdate -label dbg_en                      /tb_computer/dbg_en

configure wave -namecolwidth 110 -valuecolwidth 80 -timelineunits ns
update
run -all
wave zoom range 0ns 1300ns
