#!/usr/bin/env python3
"""Instruction-set simulator for RV32I: golden model for the RTL retire trace."""
import sys

DATA_BASE = 0x10000000
MMIO_BASE = 0x20000000
EXIT_ADDR = 0x2000001C
IMEM_WORDS = 4096
DMEM_WORDS = 4096
M32 = 0xFFFFFFFF


class IssError(Exception):
    pass


def sx(v, bits):
    v &= (1 << bits) - 1
    return v - (1 << bits) if v >> (bits - 1) else v


def load_hex(path):
    return [int(l.strip(), 16) for l in open(path) if l.strip()]


class Iss:
    def __init__(self, prog, data=None):
        self.imem = list(prog) + [0x13] * (IMEM_WORDS - len(prog))
        self.dmem = bytearray(DMEM_WORDS * 4)
        for i, w in enumerate(data or []):
            self.dmem[4 * i:4 * i + 4] = w.to_bytes(4, "little")
        self.x = [0] * 32
        self.pc = 0
        self.uart = []
        self.exit_code = None
        self.steps = 0

    def load(self, addr, size, signed):
        if addr % size:
            raise IssError(f"misaligned load {addr:#x}")
        if DATA_BASE <= addr < DATA_BASE + DMEM_WORDS * 4:
            off = addr - DATA_BASE
            v = int.from_bytes(self.dmem[off:off + size], "little")
        elif addr >> 28 == 2:
            if addr == MMIO_BASE + 4:
                v = 1
            elif addr == MMIO_BASE + 0x14:
                v = self.steps
            else:
                v = 0
        else:
            raise IssError(f"load from unmapped address {addr:#x}")
        return sx(v, 8 * size) & M32 if signed else v

    def store(self, addr, size, val):
        if addr % size:
            raise IssError(f"misaligned store {addr:#x}")
        if DATA_BASE <= addr < DATA_BASE + DMEM_WORDS * 4:
            off = addr - DATA_BASE
            self.dmem[off:off + size] = (val & ((1 << (8 * size)) - 1)).to_bytes(size, "little")
        elif addr >> 28 == 2:
            if addr == MMIO_BASE:
                self.uart.append(val & 0xFF)
            elif addr == EXIT_ADDR:
                self.exit_code = val & M32
        else:
            raise IssError(f"store to unmapped address {addr:#x}")

    def step(self):
        pc = self.pc
        if pc % 4 or not 0 <= pc < IMEM_WORDS * 4:
            raise IssError(f"bad pc {pc:#x}")
        ins = self.imem[pc >> 2]
        op = ins & 0x7F
        rd = (ins >> 7) & 31
        f3 = (ins >> 12) & 7
        rs1 = (ins >> 15) & 31
        rs2 = (ins >> 20) & 31
        f7 = ins >> 25
        a, b = self.x[rs1], self.x[rs2]
        npc = (pc + 4) & M32
        wr = None
        st = None
        if op == 0x37:
            wr = ins & 0xFFFFF000
        elif op == 0x17:
            wr = (pc + (ins & 0xFFFFF000)) & M32
        elif op == 0x6F:
            imm = sx(((ins >> 31) << 20) | (((ins >> 12) & 0xFF) << 12) | (((ins >> 20) & 1) << 11) |
                     (((ins >> 21) & 0x3FF) << 1), 21)
            wr = npc
            npc = (pc + imm) & M32
        elif op == 0x67:
            wr = npc
            npc = (a + sx(ins >> 20, 12)) & M32 & ~1
        elif op == 0x63:
            imm = sx(((ins >> 31) << 12) | (((ins >> 7) & 1) << 11) | (((ins >> 25) & 0x3F) << 5) |
                     (((ins >> 8) & 0xF) << 1), 13)
            sa, sb = sx(a, 32), sx(b, 32)
            t = {0: a == b, 1: a != b, 4: sa < sb, 5: sa >= sb, 6: a < b, 7: a >= b}.get(f3)
            if t is None:
                raise IssError(f"bad branch funct3 at {pc:#x}")
            if t:
                npc = (pc + imm) & M32
        elif op == 0x03:
            addr = (a + sx(ins >> 20, 12)) & M32
            size = {0: 1, 1: 2, 2: 4, 4: 1, 5: 2}.get(f3)
            if size is None:
                raise IssError(f"bad load funct3 at {pc:#x}")
            wr = self.load(addr, size, f3 < 3)
        elif op == 0x23:
            imm = sx(((ins >> 25) << 5) | ((ins >> 7) & 31), 12)
            addr = (a + imm) & M32
            size = {0: 1, 1: 2, 2: 4}.get(f3)
            if size is None:
                raise IssError(f"bad store funct3 at {pc:#x}")
            self.store(addr, size, b)
            lane = addr & 3
            strb = ((1 << size) - 1) << lane
            data = ((b & ((1 << (8 * size)) - 1)) << (8 * lane)) & M32
            st = (addr, data, strb)
        elif op in (0x13, 0x33):
            if op == 0x13:
                imm = sx(ins >> 20, 12)
                bb = imm & M32
                sub = False
                sra = f3 == 5 and (ins >> 30) & 1
            else:
                bb = b
                sub = f3 == 0 and (ins >> 30) & 1
                sra = f3 == 5 and (ins >> 30) & 1
            sh = bb & 31
            wr = {0: (a - bb if sub else a + bb) & M32,
                  1: (a << sh) & M32,
                  2: int(sx(a, 32) < sx(bb, 32)),
                  3: int(a < bb),
                  4: a ^ bb,
                  5: (sx(a, 32) >> sh) & M32 if sra else a >> sh,
                  6: a | bb,
                  7: a & bb}[f3]
        else:
            raise IssError(f"unsupported instruction {ins:08x} at {pc:#x}")
        rdw = 0
        dat = 0
        if wr is not None and rd != 0:
            self.x[rd] = wr & M32
            rdw, dat = rd, wr & M32
        line = f"{pc:08x} {ins:08x} {rdw:02d} {dat:08x}"
        if st:
            line += f" ST {st[0]:08x} {st[1]:08x} {st[2]:x}"
        self.pc = npc
        self.steps += 1
        return line

    def run(self, max_steps=2_000_000):
        trace = []
        while self.exit_code is None:
            if self.steps >= max_steps:
                raise IssError("step limit reached")
            trace.append(self.step())
        return trace


def run_files(hexfile, datafile=None, max_steps=2_000_000):
    data = load_hex(datafile) if datafile else None
    iss = Iss(load_hex(hexfile), data)
    trace = iss.run(max_steps)
    return iss, trace


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit("usage: rviss.py prog.hex [data.hex]")
    iss, trace = run_files(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else None)
    print("\n".join(trace))
    print(f"# exit={iss.exit_code} steps={iss.steps} uart={bytes(iss.uart)!r}", file=sys.stderr)
