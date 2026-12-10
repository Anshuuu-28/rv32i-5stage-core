#!/usr/bin/env bash
set -euo pipefail
CORE="rtl/rv_core.sv rtl/rv_alu.sv rtl/rv_decode.sv rtl/rv_imm.sv rtl/regfile.sv rtl/bht.sv"
SOC="rtl/soc.sv rtl/baud_gen.sv rtl/uart_tx.sv rtl/uart_rx.sv"
verilator --lint-only -Wall -Wno-UNUSEDPARAM -Irtl --top-module rv_core $CORE && echo "lint ok: rv_core"
verilator --lint-only -Wall -Wno-UNUSEDPARAM -Irtl --top-module soc $CORE $SOC && echo "lint ok: soc"
verilator --lint-only -Wall -Wno-UNUSEDPARAM -Irtl --top-module soc_top $CORE $SOC rtl/soc_top.sv && echo "lint ok: soc_top"
