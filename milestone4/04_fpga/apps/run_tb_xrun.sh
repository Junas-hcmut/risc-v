#!/bin/bash
# Board-level test of apps.s with Cadence Xcelium (lab server).
# Usage (inside 04_fpga/apps):  bash run_tb_xrun.sh de10    or    bash run_tb_xrun.sh de2
set -e
cd "$(dirname "$0")"
BOARD=${1:-de10}
if [ "$BOARD" = de2 ]; then DEF="+define+DE2 +define+IMEM_ADDR_WIDTH=14"; else DEF=""; fi
xrun -quiet -nocopyright -sv -timescale 1ns/100ps -access +rwc +define+IMEM_4B $DEF \
     ../../00_src/*.sv ../$BOARD/${BOARD}_top.sv tb_apps.sv -top tb_apps | tee sim_${BOARD}.log
grep TOTAL sim_${BOARD}.log
