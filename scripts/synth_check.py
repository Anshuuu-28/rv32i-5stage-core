#!/usr/bin/env python3
"""Yosys synthesizability check and rough Xilinx-7 resource estimate (not Vivado numbers)."""
import json
import os
import re
import subprocess
import sys

os.makedirs("build/synth", exist_ok=True)
CORE = ["rtl/rv_core.sv", "rtl/rv_alu.sv", "rtl/rv_decode.sv", "rtl/rv_imm.sv", "rtl/regfile.sv", "rtl/bht.sv"]
SOC = ["rtl/soc.sv", "rtl/baud_gen.sv", "rtl/uart_tx.sv", "rtl/uart_rx.sv"]
DESIGNS = [("rv_core", CORE), ("soc_top", CORE + SOC + ["rtl/soc_top.sv"])]

print(f"{'design':<10}{'LUT':>7}{'FF':>7}{'RAM prim':>10}")
for top, files in DESIGNS:
    js = f"build/synth/{top}.json"
    script = (f"read_verilog -sv -Irtl {' '.join(files)}; hierarchy -check -top {top}; "
              f"synth_xilinx -family xc7 -top {top} -flatten; tee -q -o {js} stat -json")
    r = subprocess.run(["yosys", "-q", "-p", script], capture_output=True, text=True)
    if r.returncode != 0:
        print(r.stdout[-2000:], r.stderr[-2000:])
        sys.exit(f"synthesis failed for {top}")
    data = json.load(open(js))
    mod = data["modules"].get(top) or data["modules"][f"\\{top}"]
    c = mod["num_cells_by_type"]
    lut = sum(v for k, v in c.items() if re.fullmatch(r"LUT[1-6]", k))
    ff = sum(v for k, v in c.items() if re.fullmatch(r"FD[CPRS]E?", k))
    ram = sum(v for k, v in c.items() if k.startswith(("RAM", "RAMB")))
    print(f"{top:<10}{lut:>7}{ff:>7}{ram:>10}")
