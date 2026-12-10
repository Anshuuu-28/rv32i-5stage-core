#!/usr/bin/env bash
# usage: vbuild.sh <BP_EN 0|1>   builds build/rv_tb_bp<N>/Vrv_tb
set -euo pipefail
bp=${1:-1}
out=build/rv_tb_bp$bp
mkdir -p build
sed "s/__TOP__/rv_tb/g" scripts/sim_main.cpp.in > build/rv_tb_main.cpp
rm -rf "$out"
verilator --cc --exe --build --timing --assert --coverage -Wno-fatal -Wno-lint -Wno-style \
  -Irtl -GBP_EN=$bp --top-module rv_tb --Mdir "$out" \
  rtl/rv_core.sv rtl/rv_alu.sv rtl/rv_decode.sv rtl/rv_imm.sv rtl/regfile.sv rtl/bht.sv \
  rtl/soc.sv rtl/baud_gen.sv rtl/uart_tx.sv rtl/uart_rx.sv \
  $(ls sva/*.sv 2>/dev/null) tb/rv_tb.sv "$PWD/build/rv_tb_main.cpp" >"$out.log" 2>&1 || { cat "$out.log"; exit 1; }
echo "built $out"
