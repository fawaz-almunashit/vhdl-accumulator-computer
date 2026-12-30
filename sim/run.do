################################################################################
#  run.do  -  compile and test the accumulator computer in ModelSim
#
#  Batch : cd sim ; vsim -c -do run.do
#  GUI   : change to the sim folder in ModelSim, then type  do run.do
#
#  Compiles every source file, runs the three self-checking testbenches and
#  quits. Everything printed is also saved in transcript.txt.
################################################################################
onbreak {resume}
onerror {quit -f -code 1}
transcript file transcript.txt

# fresh work library
if {[file exists work]} { vdel -lib work -all }
vlib work
vmap work work

# compile: design units in dependency order, then the testbenches
foreach f {cpu_pkg rom_256x12 ram_256x8 alu8 ac_reg pc ir controller computer_top} {
  vcom -93 -work work ../rtl/$f.vhd
}
foreach f {tb_memory tb_alu8 tb_computer} {
  vcom -93 -work work ../tb/$f.vhd
}

# elaborate and run every testbench until it stops by itself
foreach tb {tb_memory tb_alu8 tb_computer} {
  vsim work.$tb
  run -all
  quit -sim
}

echo "run.do finished: see the SUMMARY / RESULT lines above"
quit -f
