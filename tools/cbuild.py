#!/usr/bin/env python3
"""Compile a freestanding C file to prefix.hex / prefix.data.hex with the RISC-V GCC."""
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
CC = "riscv64-unknown-elf-gcc"
OBJCOPY = "riscv64-unknown-elf-objcopy"


def available():
    return shutil.which(CC) is not None


def words(path):
    b = open(path, "rb").read()
    b += b"\x00" * (-len(b) % 4)
    return [int.from_bytes(b[i:i + 4], "little") for i in range(0, len(b), 4)] or [0]


def build(src, prefix):
    os.makedirs(os.path.dirname(prefix), exist_ok=True)
    elf = prefix + ".elf"
    sw = os.path.join(ROOT, "sw", "c")
    subprocess.run([CC, "-march=rv32i", "-mabi=ilp32", "-O2", "-ffreestanding", "-nostdlib",
                    "-nostartfiles", "-mno-relax", "-fno-pic", "-Wall", "-Wextra",
                    "-T", os.path.join(sw, "link.ld"), os.path.join(sw, "crt0.S"), src, "-o", elf],
                   check=True)
    subprocess.run([OBJCOPY, "-O", "binary", "-j", ".text", elf, prefix + ".text.bin"], check=True)
    subprocess.run([OBJCOPY, "-O", "binary", "-j", ".rodata", "-j", ".data", elf, prefix + ".data.bin"], check=True)
    for suffix, binf in ((".hex", ".text.bin"), (".data.hex", ".data.bin")):
        with open(prefix + suffix, "w") as f:
            for w in words(prefix + binf):
                f.write(f"{w:08x}\n")


if __name__ == "__main__":
    build(sys.argv[1], sys.argv[2])
