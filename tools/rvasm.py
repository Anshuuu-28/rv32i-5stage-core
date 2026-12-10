#!/usr/bin/env python3
"""Small two-pass RV32I assembler. Text at 0x0, data at 0x10000000."""
import re
import sys

DATA_BASE = 0x10000000

REGS = {f"x{i}": i for i in range(32)}
REGS.update({n: i for i, n in enumerate(
    "zero ra sp gp tp t0 t1 t2 s0 s1 a0 a1 a2 a3 a4 a5 a6 a7 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 t3 t4 t5 t6".split())})
REGS["fp"] = 8

R_OPS = {"add": (0, 0x00), "sub": (0, 0x20), "sll": (1, 0), "slt": (2, 0), "sltu": (3, 0),
         "xor": (4, 0), "srl": (5, 0), "sra": (5, 0x20), "or": (6, 0), "and": (7, 0)}
I_OPS = {"addi": 0, "slti": 2, "sltiu": 3, "xori": 4, "ori": 6, "andi": 7}
SH_OPS = {"slli": (1, 0x00), "srli": (5, 0x00), "srai": (5, 0x20)}
LOADS = {"lb": 0, "lh": 1, "lw": 2, "lbu": 4, "lhu": 5}
STORES = {"sb": 0, "sh": 1, "sw": 2}
BRANCHES = {"beq": 0, "bne": 1, "blt": 4, "bge": 5, "bltu": 6, "bgeu": 7}


class AsmError(Exception):
    pass


def sx(v, bits):
    v &= (1 << bits) - 1
    return v - (1 << bits) if v >> (bits - 1) else v


def enc_r(op, rd, f3, rs1, rs2, f7):
    return (f7 << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | op


def enc_i(op, rd, f3, rs1, imm):
    return ((imm & 0xFFF) << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | op


def enc_s(op, f3, rs1, rs2, imm):
    return (((imm >> 5) & 0x7F) << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | ((imm & 0x1F) << 7) | op


def enc_b(op, f3, rs1, rs2, imm):
    return (((imm >> 12) & 1) << 31) | (((imm >> 5) & 0x3F) << 25) | (rs2 << 20) | (rs1 << 15) | \
           (f3 << 12) | (((imm >> 1) & 0xF) << 8) | (((imm >> 11) & 1) << 7) | op


def enc_u(op, rd, imm20):
    return ((imm20 & 0xFFFFF) << 12) | (rd << 7) | op


def enc_j(op, rd, imm):
    return (((imm >> 20) & 1) << 31) | (((imm >> 1) & 0x3FF) << 21) | (((imm >> 11) & 1) << 20) | \
           (((imm >> 12) & 0xFF) << 12) | (rd << 7) | op


class Assembler:
    def __init__(self):
        self.sym = {}
        self.items = []
        self.sizes = {}
        self.text_size = 0
        self.data_size = 0

    def ev(self, expr, lineno, allow_unknown=False):
        e = expr.strip()
        def repl(m):
            name = m.group(0)
            if name in self.sym:
                return str(self.sym[name])
            if re.fullmatch(r"0[xX][0-9a-fA-F]+|\d+", name):
                return name
            if allow_unknown:
                raise KeyError(name)
            raise AsmError(f"line {lineno}: unknown symbol '{name}'")
        e = re.sub(r"0[xX][0-9a-fA-F]+|[A-Za-z_.][A-Za-z_0-9.]*|\d+", repl, e)
        if not re.fullmatch(r"[0-9a-fA-FxX+\-*()<>&|~ ]*", e):
            raise AsmError(f"line {lineno}: bad expression '{expr}'")
        return int(eval(e, {"__builtins__": {}}, {}))

    def reg(self, tok, lineno):
        t = tok.strip()
        if t not in REGS:
            raise AsmError(f"line {lineno}: bad register '{tok}'")
        return REGS[t]

    def mem_operand(self, tok, lineno):
        m = re.fullmatch(r"\s*(.*)\((\w+)\)\s*", tok)
        if not m:
            raise AsmError(f"line {lineno}: bad memory operand '{tok}'")
        off = m.group(1).strip() or "0"
        return off, self.reg(m.group(2), lineno)

    def parse(self, text):
        section = "text"
        addr = {"text": 0, "data": DATA_BASE}
        for lineno, raw in enumerate(text.splitlines(), 1):
            line = re.sub(r"(#|//).*", "", raw).strip()
            while True:
                m = re.match(r"^([A-Za-z_.][A-Za-z_0-9.]*):\s*(.*)$", line)
                if not m:
                    break
                if m.group(1) in self.sym:
                    raise AsmError(f"line {lineno}: duplicate label '{m.group(1)}'")
                self.sym[m.group(1)] = addr[section]
                line = m.group(2)
            if not line:
                continue
            parts = line.split(None, 1)
            mn = parts[0].lower()
            if mn in (".ascii", ".asciz", ".string"):
                import ast
                try:
                    txt = ast.literal_eval(parts[1].strip())
                except (ValueError, SyntaxError, IndexError):
                    raise AsmError(f"line {lineno}: bad string literal")
                data = txt.encode("latin-1") + (b"\0" if mn != ".ascii" else b"")
                self.items.append((section, addr[section], ".bytes", data, lineno))
                addr[section] += len(data)
                continue
            args = [a.strip() for a in parts[1].split(",")] if len(parts) > 1 else []
            if mn == ".text":
                section = "text"
            elif mn == ".data":
                section = "data"
            elif mn == ".equ":
                self.sym[args[0]] = self.ev(args[1], lineno)
            elif mn in (".word", ".half", ".byte"):
                sz = {".word": 4, ".half": 2, ".byte": 1}[mn]
                self.items.append((section, addr[section], mn, args, lineno))
                addr[section] += sz * len(args)
            elif mn == ".space":
                n = self.ev(args[0], lineno)
                self.items.append((section, addr[section], mn, args, lineno))
                addr[section] += n
            elif mn == ".align":
                a = 1 << self.ev(args[0], lineno)
                addr[section] = (addr[section] + a - 1) & ~(a - 1)
            elif mn.startswith("."):
                raise AsmError(f"line {lineno}: unknown directive {mn}")
            else:
                if section != "text":
                    raise AsmError(f"line {lineno}: instruction outside .text")
                n = self.insn_size(mn, args, lineno)
                self.sizes[addr[section]] = n
                self.items.append((section, addr[section], mn, args, lineno))
                addr[section] += 4 * n
        self.text_size = addr["text"]
        self.data_size = addr["data"] - DATA_BASE

    def insn_size(self, mn, args, lineno):
        if mn == "la":
            return 2
        if mn == "li":
            try:
                v = self.ev(args[1], lineno, allow_unknown=True)
            except KeyError:
                return 2
            return 1 if -2048 <= v <= 2047 else 2
        return 1

    def encode(self, pc, mn, a, ln):
        R = lambda t: self.reg(t, ln)
        E = lambda t: self.ev(t, ln)
        def target(t):
            return 0 if t.strip() == "." else E(t) - pc
        if mn == "nop":
            return [enc_i(0x13, 0, 0, 0, 0)]
        if mn == "mv":
            return [enc_i(0x13, R(a[0]), 0, R(a[1]), 0)]
        if mn == "not":
            return [enc_i(0x13, R(a[0]), 4, R(a[1]), -1)]
        if mn == "neg":
            return [enc_r(0x33, R(a[0]), 0, 0, R(a[1]), 0x20)]
        if mn == "seqz":
            return [enc_i(0x13, R(a[0]), 3, R(a[1]), 1)]
        if mn == "snez":
            return [enc_r(0x33, R(a[0]), 3, 0, R(a[1]), 0)]
        if mn in ("li", "la"):
            return None
        if mn == "j":
            return [enc_j(0x6F, 0, target(a[0]))]
        if mn == "jal":
            if len(a) == 1:
                return [enc_j(0x6F, 1, target(a[0]))]
            return [enc_j(0x6F, R(a[0]), target(a[1]))]
        if mn == "jr":
            return [enc_i(0x67, 0, 0, R(a[0]), 0)]
        if mn == "ret":
            return [enc_i(0x67, 0, 0, 1, 0)]
        if mn == "jalr":
            if len(a) == 1:
                return [enc_i(0x67, 1, 0, R(a[0]), 0)]
            if len(a) == 2 and "(" in a[1]:
                off, rs = self.mem_operand(a[1], ln)
                return [enc_i(0x67, R(a[0]), 0, rs, E(off))]
            return [enc_i(0x67, R(a[0]), 0, R(a[1]), E(a[2]) if len(a) > 2 else 0)]
        if mn in R_OPS:
            f3, f7 = R_OPS[mn]
            return [enc_r(0x33, R(a[0]), f3, R(a[1]), R(a[2]), f7)]
        if mn in I_OPS:
            v = E(a[2])
            if not -2048 <= v <= 2047:
                raise AsmError(f"line {ln}: immediate {v} out of range")
            return [enc_i(0x13, R(a[0]), I_OPS[mn], R(a[1]), v)]
        if mn in SH_OPS:
            f3, f7 = SH_OPS[mn]
            sh = E(a[2])
            if not 0 <= sh < 32:
                raise AsmError(f"line {ln}: bad shift amount")
            return [enc_i(0x13, R(a[0]), f3, R(a[1]), (f7 << 5) | sh)]
        if mn in LOADS:
            off, rs = self.mem_operand(a[1], ln)
            return [enc_i(0x03, R(a[0]), LOADS[mn], rs, E(off))]
        if mn in STORES:
            off, rs = self.mem_operand(a[1], ln)
            return [enc_s(0x23, STORES[mn], rs, R(a[0]), E(off))]
        if mn in BRANCHES:
            return [enc_b(0x63, BRANCHES[mn], R(a[0]), R(a[1]), target(a[2]))]
        swap = {"bgt": "blt", "ble": "bge", "bgtu": "bltu", "bleu": "bgeu"}
        if mn in swap:
            return [enc_b(0x63, BRANCHES[swap[mn]], R(a[1]), R(a[0]), target(a[2]))]
        zero_br = {"beqz": ("beq", 0), "bnez": ("bne", 0), "bltz": ("blt", 0), "bgez": ("bge", 0)}
        if mn in zero_br:
            return [enc_b(0x63, BRANCHES[zero_br[mn][0]], R(a[0]), 0, target(a[1]))]
        if mn == "blez":
            return [enc_b(0x63, BRANCHES["bge"], 0, R(a[0]), target(a[1]))]
        if mn == "bgtz":
            return [enc_b(0x63, BRANCHES["blt"], 0, R(a[0]), target(a[1]))]
        if mn == "lui":
            return [enc_u(0x37, R(a[0]), E(a[1]))]
        if mn == "auipc":
            return [enc_u(0x17, R(a[0]), E(a[1]))]
        raise AsmError(f"line {ln}: unknown instruction '{mn}'")

    def assemble(self, text):
        self.parse(text)
        text_bytes = bytearray(self.text_size)
        data_bytes = bytearray(self.data_size)
        for section, addr, mn, args, ln in self.items:
            if mn == ".bytes":
                buf = data_bytes if section == "data" else text_bytes
                base = DATA_BASE if section == "data" else 0
                buf[addr - base: addr - base + len(args)] = args
                continue
            if section == "data" or mn in (".word", ".half", ".byte", ".space"):
                buf = data_bytes if section == "data" else text_bytes
                base = DATA_BASE if section == "data" else 0
                off = addr - base
                if mn == ".space":
                    continue
                sz = {".word": 4, ".half": 2, ".byte": 1}[mn]
                for i, a in enumerate(args):
                    v = self.ev(a, ln) & ((1 << (8 * sz)) - 1)
                    buf[off + i * sz: off + (i + 1) * sz] = v.to_bytes(sz, "little")
                continue
            if mn in ("li", "la"):
                rd = self.reg(args[0], ln)
                v = self.ev(args[1], ln) & 0xFFFFFFFF
                nwords = self.sizes[addr]
                if nwords == 1:
                    words = [enc_i(0x13, rd, 0, 0, sx(v, 12))]
                else:
                    hi = ((v + 0x800) >> 12) & 0xFFFFF
                    words = [enc_u(0x37, rd, hi), enc_i(0x13, rd, 0, rd, sx(v & 0xFFF, 12))]
            else:
                words = self.encode(addr, mn, args, ln)
            for i, w in enumerate(words):
                text_bytes[addr + 4 * i: addr + 4 * i + 4] = (w & 0xFFFFFFFF).to_bytes(4, "little")
        return bytes(text_bytes), bytes(data_bytes), self.sym


def to_words(b):
    b = b + b"\x00" * (-len(b) % 4)
    return [int.from_bytes(b[i:i + 4], "little") for i in range(0, len(b), 4)]


def write_hex(path, words):
    with open(path, "w") as f:
        for w in words:
            f.write(f"{w:08x}\n")


def assemble_file(src, prefix):
    asm = Assembler()
    text, data, sym = asm.assemble(open(src).read())
    write_hex(prefix + ".hex", to_words(text) or [0x13])
    write_hex(prefix + ".data.hex", to_words(data) or [0])
    return sym


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit("usage: rvasm.py prog.s out_prefix")
    try:
        assemble_file(sys.argv[1], sys.argv[2])
    except AsmError as e:
        sys.exit(f"asm error: {e}")
