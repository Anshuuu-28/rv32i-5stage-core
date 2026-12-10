# core only, out-of-context, 100 MHz target: vivado -mode batch -source fpga/ooc_core.tcl
set part xc7a35tcpg236-1
file mkdir fpga/ooc
create_project -in_memory -part $part
set_property include_dirs rtl [current_fileset]
read_verilog -sv [list rtl/rv_core.sv rtl/rv_alu.sv rtl/rv_decode.sv rtl/rv_imm.sv rtl/regfile.sv rtl/bht.sv]
synth_design -top rv_core -mode out_of_context
create_clock -period 10.000 -name clk [get_ports clk]
opt_design
place_design
route_design
report_utilization    -file fpga/ooc/rv_core_util.rpt
report_timing_summary -file fpga/ooc/rv_core_timing.rpt
