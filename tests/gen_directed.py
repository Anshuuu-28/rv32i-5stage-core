"""Generates ALU directed tests; expected values come from plain Python integer math."""
M = 0xFFFFFFFF
VALS = [0, 1, 2, -1, -2, 0x7FFFFFFF, -0x80000000, 0x12345678, 0xFFFF, 0x80000000, 31, 32]
IMMS = [0, 1, -1, 2047, -2048, 5, -5, 0x555]
SHAMTS = [0, 1, 5, 15, 31]


def s32(v):
    v &= M
    return v - (1 << 32) if v >> 31 else v


def ref(op, a, b):
    ua, ub = a & M, b & M
    sa, sb = s32(a), s32(b)
    sh = ub & 31
    return {
        "add": ua + ub, "sub": ua - ub, "sll": ua << sh, "srl": ua >> sh, "sra": sa >> sh,
        "slt": int(sa < sb), "sltu": int(ua < ub), "xor": ua ^ ub, "or": ua | ub, "and": ua & ub,
    }[op] & M


def generate():
    out = {}
    for op in ["add", "sub", "sll", "slt", "sltu", "xor", "srl", "sra", "or", "and"]:
        lines = []
        for a in VALS:
            for b in VALS:
                lines += [f"li x1, {a}", f"li x2, {b}", f"{op} x3, x1, x2",
                          f"li x4, {ref(op, a, b)}", "bne x3, x4, fail",
                          f"{op} x5, x1, x1", f"li x4, {ref(op, a, a)}", "bne x5, x4, fail",
                          f"mv x6, x1", f"{op} x6, x6, x2", f"li x4, {ref(op, a, b)}", "bne x6, x4, fail"]
        lines.append("j pass")
        out[f"alu_{op}"] = "\n".join(lines) + "\n"
    for op, base in [("addi", "add"), ("slti", "slt"), ("sltiu", "sltu"), ("xori", "xor"),
                     ("ori", "or"), ("andi", "and")]:
        lines = []
        for a in VALS:
            for i in IMMS:
                lines += [f"li x1, {a}", f"{op} x3, x1, {i}", f"li x4, {ref(base, a, i)}", "bne x3, x4, fail"]
        lines.append("j pass")
        out[f"alui_{op}"] = "\n".join(lines) + "\n"
    for op, base in [("slli", "sll"), ("srli", "srl"), ("srai", "sra")]:
        lines = []
        for a in VALS:
            for s in SHAMTS:
                lines += [f"li x1, {a}", f"{op} x3, x1, {s}", f"li x4, {ref(base, a, s)}", "bne x3, x4, fail"]
        lines.append("j pass")
        out[f"alui_{op}"] = "\n".join(lines) + "\n"
    return out
