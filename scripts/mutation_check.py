#!/usr/bin/env python3
"""Inject single-line bugs into the RTL, rebuild, and confirm the regression fails.
usage: mutation_check.py [first last]   (0-based, inclusive)"""
import subprocess
import sys

M = [
 ("rtl/rv_core.sv", "if (regw_mem && rd_mem == rs1_ex)     fwd_a_sel = 2'd1;", "if (1'b0) fwd_a_sel = 2'd1;"),
 ("rtl/rv_core.sv", "else if (regw_wb && rd_wb == rs2_ex)  fwd_b_sel = 2'd2;", "else if (1'b0) fwd_b_sel = 2'd2;"),
 ("rtl/rv_core.sv", "assign stall = valid_id && load_ex", "assign stall = 1'b0 && valid_id && load_ex"),
 ("rtl/rv_core.sv", "((id_uses_rs1 && id_rs1 == rd_ex) || (id_uses_rs2 && id_rs2 == rd_ex))", "((id_uses_rs1 && id_rs1 == rd_ex))"),
 ("rtl/regfile.sv", "(we && wa == ra1) ? wd : r[ra1]", "r[ra1]"),
 ("rtl/rv_core.sv", "assign ex_redirect = jalr_ex || mispredict;", "assign ex_redirect = mispredict;"),
 ("rtl/rv_core.sv", "(cmp != pred_ex)", "(cmp && !pred_ex)"),
 ("rtl/rv_core.sv", "wire id_bubble = rst || ex_redirect || stall || !valid_id;", "wire id_bubble = rst || stall || !valid_id;"),
 ("rtl/rv_core.sv", "if (rst || ex_redirect || (!stall && id_redirect)) begin", "if (rst || (!stall && id_redirect)) begin"),
 ("rtl/rv_core.sv", "(jal_ex || jalr_ex) ? (pc_ex + 32'd4)", "(jal_ex || jalr_ex) ? pc_ex"),
 ("rtl/rv_core.sv", "3'b000:  load_data = {{24{shifted[7]}},  shifted[7:0]};", "3'b000:  load_data = {24'b0, shifted[7:0]};"),
 ("rtl/rv_alu.sv", "A_SRA:   y = 32'($signed(a) >>> b[4:0]);", "A_SRA:   y = a >> b[4:0];"),
 ("rtl/rv_core.sv", "strb = 4'b0001 << result_mem[1:0];", "strb = 4'b0001;"),
 ("rtl/rv_core.sv", "3'b100:  cmp = ($signed(fa) <  $signed(fb));", "3'b100:  cmp = (fa < fb);"),
 ("rtl/rv_core.sv", "wire [31:0] alu_a = auipc_ex ? pc_ex :", "wire [31:0] alu_a = auipc_ex ? fa :"),
 ("rtl/rv_alu.sv", "A_SLT:   y = {31'b0, $signed(a) < $signed(b)};", "A_SLT:   y = {31'b0, a < b};"),
 ("rtl/rv_core.sv", "& 32'hFFFF_FFFE)", "& 32'hFFFF_FFFF)"),
 ("rtl/rv_decode.sv", "uses_rs2    = is_branch || is_store || (opcode == OP_REG);", "uses_rs2    = is_branch || (opcode == OP_REG);"),
 ("rtl/rv_core.sv", "else if (stall)        pc_f <= pc_f;", "else if (1'b0)         pc_f <= pc_f;"),
]

lo, hi = (int(sys.argv[1]), int(sys.argv[2])) if len(sys.argv) == 3 else (0, len(M) - 1)
def regress():
    b = subprocess.run(["scripts/vbuild.sh", "1"], capture_output=True, text=True)
    if b.returncode != 0:
        return "build-error"
    r = subprocess.run(["python3", "tools/run_tests.py", "--bp", "1", "--suite", "random", "--seeds", "40", "-j", "8"],
                       capture_output=True, text=True)
    if r.returncode != 0:
        return "killed"
    r = subprocess.run(["python3", "tools/run_tests.py", "--bp", "1", "--suite", "directed", "-j", "8"],
                       capture_output=True, text=True)
    return "killed" if r.returncode != 0 else "SURVIVED"

if lo == 0:
    if regress() != "SURVIVED":
        sys.exit("baseline regression fails; fix before mutating")
survived = 0
for path, old, new in M[lo:hi + 1]:
    src = open(path).read()
    if old not in src:
        sys.exit(f"pattern not found in {path}: {old}")
    open(path, "w").write(src.replace(old, new, 1))
    try:
        res = regress()
    finally:
        open(path, "w").write(src)
    survived += res != "killed"
    print(f"{res:<12}{path}: {old[:60]}  ->  {new[:40]}", flush=True)
print(f"{hi - lo + 1 - survived}/{hi - lo + 1} killed")
sys.exit(1 if survived else 0)
