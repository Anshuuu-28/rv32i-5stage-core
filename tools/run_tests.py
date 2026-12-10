#!/usr/bin/env python3
"""Regression runner: assemble -> ISS -> RTL -> compare retire traces."""
import argparse
import concurrent.futures as cf
import glob
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import randgen  # noqa: E402
import rvasm    # noqa: E402
import rviss    # noqa: E402

REQUIRED_COV = ["fwd_mem_a", "fwd_mem_b", "fwd_wb_a", "fwd_wb_b", "stall", "branch", "taken",
                "mispredict", "jal", "jalr", "load", "store", "id_redirect", "ex_redirect"]


def run_rtl(bp, name, hexf, dataf, trace, maxcycles=300_000, rx=None, timeout_ok=False):
    wd = os.path.join(ROOT, "build", "run", f"bp{bp}", name)
    os.makedirs(wd, exist_ok=True)
    exe = os.path.join(ROOT, "build", f"rv_tb_bp{bp}", "Vrv_tb")
    cmd = [exe, f"+hex={hexf}", f"+trace={trace}", f"+maxcycles={maxcycles}"]
    if dataf:
        cmd.append(f"+data={dataf}")
    if rx:
        cmd.append(f"+rx={rx}")
    if timeout_ok:
        cmd.append("+timeout_ok")
    p = subprocess.run(cmd, cwd=wd, capture_output=True, text=True)
    cov = os.path.join(wd, "coverage.dat")
    if os.path.exists(cov):
        os.makedirs(os.path.join(ROOT, "build", "cov"), exist_ok=True)
        shutil.copy(cov, os.path.join(ROOT, "build", "cov", f"rv_{name}_bp{bp}.dat"))
    return p


def parse(out):
    res = {}
    m = re.search(r"EXIT code=(\d+) cycles=(\d+) retired=(\d+)", out)
    if m:
        res["exit"], res["cycles"], res["retired"] = map(int, m.groups())
    m = re.search(r"^UART: (.*)$", out, re.M)
    res["uart"] = m.group(1) if m else ""
    m = re.search(r"^COV (.*)$", out, re.M)
    res["cov"] = {k: int(v) for k, v in (kv.split("=") for kv in m.group(1).split())} if m else {}
    return res


def run_case(bp, name, asm_text, expect_exit=0, uart=None, compare=True, rx=None, maxcycles=300_000, timeout_ok=False):
    tdir = os.path.join(ROOT, "build", "tests")
    os.makedirs(tdir, exist_ok=True)
    prefix = os.path.join(tdir, name)
    if asm_text is not None:
        src = os.path.join(tdir, name + ".s")
        open(src, "w").write(asm_text)
        try:
            rvasm.assemble_file(src, prefix)
        except rvasm.AsmError as e:
            return dict(name=name, ok=False, msg=f"assembler: {e}")
    hexf, dataf = prefix + ".hex", prefix + ".data.hex"
    expected = None
    if compare:
        try:
            iss, expected = rviss.run_files(hexf, dataf)
        except rviss.IssError as e:
            return dict(name=name, ok=False, msg=f"ISS: {e}")
    trace = os.path.join(tdir, f"{name}_bp{bp}.rtl.trace")
    p = run_rtl(bp, name, hexf, dataf, trace, maxcycles=maxcycles, rx=rx, timeout_ok=timeout_ok)
    if p.returncode != 0:
        return dict(name=name, ok=False, msg="RTL run failed: " + (p.stdout + p.stderr)[-300:])
    res = parse(p.stdout)
    res.update(name=name, ok=True, msg="")
    if res.get("exit") != expect_exit:
        res.update(ok=False, msg=f"exit code {res.get('exit')} (expected {expect_exit})")
    if uart is not None and uart not in res["uart"]:
        res.update(ok=False, msg=f"uart output {res['uart']!r} lacks {uart!r}")
    if compare and res["ok"]:
        got = [l.rstrip("\n") for l in open(trace)]
        if len(got) < len(expected):
            res.update(ok=False, msg=f"RTL retired {len(got)} < ISS {len(expected)}")
        else:
            for i, e in enumerate(expected):
                if got[i] != e:
                    res.update(ok=False, msg=f"trace mismatch at #{i}\n  ISS: {e}\n  RTL: {got[i]}")
                    break
    return res


TAILS = """
pass:
  li t6, 0x2000001C
  sw zero, 0(t6)
  j .
fail:
  li t6, 0x2000001C
  li t5, 1
  sw t5, 0(t6)
  j .
"""


def collect(suite, seeds, units):
    cases = []
    if suite in ("directed", "all"):
        for f in sorted(glob.glob(os.path.join(ROOT, "tests", "asm", "*.s"))):
            cases.append((os.path.basename(f)[:-2], open(f).read() + TAILS, dict()))
        if os.path.exists(os.path.join(ROOT, "tests", "gen_directed.py")):
            import importlib.util
            spec = importlib.util.spec_from_file_location("gen_directed", os.path.join(ROOT, "tests", "gen_directed.py"))
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            for n, t in mod.generate().items():
                cases.append((n, t + TAILS, dict()))
    if suite in ("random", "all"):
        for s in range(1, seeds + 1):
            cases.append((f"rand_{s:04d}", randgen.Gen(s).program(units), dict()))
    if suite in ("bench", "all"):
        for f in sorted(glob.glob(os.path.join(ROOT, "sw", "asm", "bench_*.s"))):
            cases.append((os.path.basename(f)[:-2], open(f).read() + TAILS, dict()))
    if suite in ("c", "all"):
        import cbuild
        if cbuild.available():
            for f in sorted(glob.glob(os.path.join(ROOT, "sw", "c", "c_*.c"))):
                n = os.path.basename(f)[:-2]
                cbuild.build(f, os.path.join(ROOT, "build", "tests", n))
                cases.append((n, None, dict()))
            for f in sorted(glob.glob(os.path.join(ROOT, "sw", "c", "demo_*.c"))):
                n = os.path.basename(f)[:-2]
                cbuild.build(f, os.path.join(ROOT, "build", "tests", n))
                u = re.search(r"//\s*EXPECT_UART:\s*(.*)", open(f).read())
                cases.append((n, None, dict(uart=u.group(1).strip() if u else None, compare=False)))
        else:
            print("note: riscv64-unknown-elf-gcc not found, skipping C suite")
    if suite in ("demo", "all"):
        for f in sorted(glob.glob(os.path.join(ROOT, "sw", "asm", "demo_*.s"))):
            txt = open(f).read()
            u = re.search(r"#\s*EXPECT_UART:\s*(.*)", txt)
            rx = re.search(r"#\s*RX_HEX:\s*(\w+)", txt)
            tmo = re.search(r"#\s*TIMEOUT_OK:\s*(\d+)", txt)
            cases.append((os.path.basename(f)[:-2], txt,
                          dict(uart=u.group(1).strip() if u else None, compare=False,
                               rx=rx.group(1) if rx else None,
                               **(dict(timeout_ok=True, maxcycles=int(tmo.group(1))) if tmo else {}))))
    return cases


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bp", type=int, default=1)
    ap.add_argument("--suite", default="all")
    ap.add_argument("--seeds", type=int, default=100)
    ap.add_argument("--units", type=int, default=150)
    ap.add_argument("-j", type=int, default=4)
    a = ap.parse_args()

    cases = collect(a.suite, a.seeds, a.units)
    with cf.ThreadPoolExecutor(a.j) as ex:
        results = list(ex.map(lambda c: run_case(a.bp, c[0], c[1], **c[2]), cases))

    fails = [r for r in results if not r["ok"]]
    cov = {}
    for r in results:
        for k, v in r.get("cov", {}).items():
            cov[k] = cov.get(k, 0) + v
    for r in results:
        if r["name"].startswith("bench_") and r["ok"]:
            print(f"BENCH {r['name']:<22} cycles={r['cycles']:<8} retired={r['retired']:<8} CPI={r['cycles'] / r['retired']:.3f}")
    print(f"bp={a.bp}: {len(results) - len(fails)}/{len(results)} passed")
    for r in fails:
        print(f"FAIL {r['name']}: {r['msg']}")
    missing = [k for k in REQUIRED_COV if cov.get(k, 0) == 0]
    if a.bp and cov.get("pred_taken", 0) == 0:
        missing.append("pred_taken")
    if a.suite in ("all", "directed") and missing:
        print("COVERAGE HOLES:", missing)
    print("COV total:", " ".join(f"{k}={v}" for k, v in sorted(cov.items())))
    sys.exit(1 if fails or (a.suite in ("all",) and missing) else 0)


if __name__ == "__main__":
    main()
