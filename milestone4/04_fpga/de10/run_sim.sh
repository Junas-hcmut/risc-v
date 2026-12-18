#!/bin/bash
cd "$(dirname "$0")"
xrun -quiet -nocopyright -sv -timescale 1ns/100ps -access +rwc +define+IMEM_4B \
     ../../00_src/*.sv de10_top.sv tb_de10_top.sv \
     -top tb_de10_top "$@"
