#!/bin/bash
cd "$(dirname "$0")"
xrun -quiet -nocopyright -sv -timescale 1ns/100ps -access +rwc +define+IMEM_4B +define+IMEM_ADDR_WIDTH=14 \
     ../../00_src/*.sv de2_top.sv tb_de2_top.sv \
     -top tb_de2_top "$@"
