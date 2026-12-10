# run from the repo root: vivado -mode batch -source fpga/build_board.tcl -tclargs basys3|nexys_a7
set board [lindex $argv 0]
array set part {basys3 xc7a35tcpg236-1 nexys_a7 xc7a100tcsg324-1}
set out fpga/out_$board
file mkdir $out
read_verilog -sv [glob rtl/*.sv]
set_property include_dirs rtl [current_fileset]
read_xdc fpga/$board.xdc
synth_design -top soc_top -part $part($board)
opt_design
place_design
route_design
report_utilization    -file $out/utilization.rpt
report_timing_summary -file $out/timing.rpt
report_power          -file $out/power.rpt
write_bitstream -force $out/soc_top.bit
