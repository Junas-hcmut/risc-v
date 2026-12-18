#!/bin/bash
# Board-level test of apps.s with Verilator (Linux / WSL).
# Usage (inside 04_fpga/apps):  bash run_tb_verilator.sh de10   or   bash run_tb_verilator.sh de2
set -e
cd "$(dirname "$0")"
BOARD=${1:-de10}
if [ "$BOARD" = de2 ]; then DEF="+define+DE2 +define+IMEM_ADDR_WIDTH=14"; else DEF=""; fi
verilator --binary --timing -Wno-fatal -Wno-lint -Wno-style -Wno-TIMESCALEMOD \
          +define+IMEM_4B $DEF --top-module tb_apps -Mdir obj_$BOARD \
          ../../00_src/*.sv ../$BOARD/${BOARD}_top.sv tb_apps.sv > build_$BOARD.log 2>&1 \
          || { tail -20 build_$BOARD.log; exit 1; }
cp app_4b.hex obj_$BOARD/
( cd obj_$BOARD && ./Vtb_apps ) | tee sim_${BOARD}.log
