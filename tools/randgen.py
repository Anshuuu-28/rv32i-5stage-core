#!/usr/bin/env python3
"""Hazard-biased random RV32I program generator. usage: randgen.py seed [units]"""
import random
import sys

R_OPS = ["add", "sub", "sll", "slt", "sltu", "xor", "srl", "sra", "or", "and"]
I_OPS = ["addi", "slti", "sltiu", "xori", "ori", "andi"]
SH_OPS = ["slli", "srli", "srai"]
BR_OPS = ["beq", "bne", "blt", "bge", "bltu", "bgeu"]
LOADS = [("lb", 1), ("lbu", 1), ("lh", 2), ("lhu", 2), ("lw", 4)]
STORES = [("sb", 1), ("sh", 2), ("sw", 4)]
EDGE = [0, 1, -1, 0x7FFFFFFF, -0x80000000, 0x80000000, 0xFF, 0xFFFF, 0x55555555, -2]


class Gen:
    def __init__(self, seed):
        self.r = random.Random(seed)
        self.hot = self.r.sample(range(1, 11), 3)
        self.units = []
        self.pending = {}
        self.nlabel = 0

    def reg(self, allow_zero=True):
        r = self.r
        if allow_zero and r.random() < 0.06:
            return 0
        return r.choice(self.hot) if r.random() < 0.55 else r.randint(1, 10)

    def dst(self):
        return 0 if self.r.random() < 0.03 else (self.r.choice(self.hot) if self.r.random() < 0.5 else self.r.randint(1, 10))

    def imm12(self):
        return self.r.choice([0, 1, -1, 2047, -2048, 31]) if self.r.random() < 0.3 else self.r.randint(-2048, 2047)

    def val32(self):
        return self.r.choice(EDGE) if self.r.random() < 0.4 else self.r.randint(-2**31, 2**32 - 1)

    def alu(self):
        r = self.r
        k = r.random()
        if k < 0.45:
            return f"{r.choice(R_OPS)} x{self.dst()}, x{self.reg()}, x{self.reg()}"
        if k < 0.80:
            return f"{r.choice(I_OPS)} x{self.dst()}, x{self.reg()}, {self.imm12()}"
        if k < 0.92:
            return f"{r.choice(SH_OPS)} x{self.dst()}, x{self.reg()}, {r.randint(0, 31)}"
        return f"{r.choice(['lui', 'auipc'])} x{self.dst()}, {r.randint(0, 0xFFFFF)}"

    def load(self, rd=None):
        op, sz = self.r.choice(LOADS)
        off = self.r.randrange(0, 256, sz)
        rd = self.dst() if rd is None else rd
        return f"{op} x{rd}, {off}(x31)", rd

    def store(self, rs=None):
        op, sz = self.r.choice(STORES)
        off = self.r.randrange(0, 256, sz)
        return f"{op} x{self.reg() if rs is None else rs}, {off}(x31)"

    def simple(self):
        k = self.r.random()
        if k < 0.6:
            return self.alu()
        if k < 0.82:
            return self.load()[0]
        return self.store()

    def label(self):
        self.nlabel += 1
        return f"L{self.nlabel}"

    def add(self, lines):
        self.units.append(lines)

    def gen_unit(self):
        r = self.r
        k = r.random()
        if k < 0.34:
            self.add([self.alu()])
        elif k < 0.46:
            self.add([self.load()[0]])
        elif k < 0.54:
            self.add([self.store()])
        elif k < 0.64:
            ld, rd = self.load()
            use = r.choice([
                f"add x{self.dst()}, x{rd}, x{self.reg()}",
                f"sub x{self.dst()}, x{self.reg()}, x{rd}",
                f"addi x{self.dst()}, x{rd}, {self.imm12()}",
                self.store(rs=rd),
                f"sw x{self.reg()}, {r.randrange(0, 256, 4)}(x31)",
            ])
            self.add([ld, use])
        elif k < 0.76:
            lab = self.label()
            self.pending[lab] = r.randint(1, 4)
            self.add([f"{r.choice(BR_OPS)} x{self.reg()}, x{self.reg()}, {lab}"])
        elif k < 0.80:
            lab = self.label()
            self.pending[lab] = r.randint(1, 3)
            self.add([f"jal x{self.dst()}, {lab}"])
        elif k < 0.85:
            skip = r.randint(0, 3)
            rd = self.dst()
            self.add(["auipc x29, 0", f"addi x29, x29, {12 + 4 * skip}", f"jalr x{rd}, 0(x29)"] +
                     [self.alu() for _ in range(skip)])
        elif k < 0.93:
            lab = self.label()
            body = [self.simple() for _ in range(r.randint(2, 5))]
            n = r.randint(2, 7)
            self.add([f"li x30, {n}", f"{lab}:"] + body + ["addi x30, x30, -1", f"bnez x30, {lab}"])
        else:
            lab = self.label()
            self.pending[lab] = 1
            ld, rd = self.load()
            self.add([ld, f"{r.choice(BR_OPS)} x{rd}, x{self.reg()}, {lab}"])

    def program(self, n):
        out = ["li x31, 0x10000000"]
        for i in range(1, 11):
            out.append(f"li x{i}, {self.val32()}")
        for i in range(16):
            out += [f"li x29, {self.val32()}", f"sw x29, {i * 4}(x31)"]
        for _ in range(n):
            self.gen_unit()
            lines = self.units.pop()
            due = [l for l, c in self.pending.items() if c == 0]
            out += lines
            for l in list(self.pending):
                self.pending[l] -= 1
            for l in [l for l, c in self.pending.items() if c <= 0]:
                out.append(f"{l}:")
                del self.pending[l]
        for l in list(self.pending):
            out.append(f"{l}:")
        out += ["li x29, 0x2000001C", "sw x0, 0(x29)", "j ."]
        return "\n".join(out) + "\n"


if __name__ == "__main__":
    seed = int(sys.argv[1])
    units = int(sys.argv[2]) if len(sys.argv) > 2 else 150
    sys.stdout.write(Gen(seed).program(units))
