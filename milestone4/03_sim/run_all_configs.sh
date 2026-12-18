#!/bin/bash
# Chay ISA_TEST va MCU_TEST cho ca 5 cau hinh, luu log va in bang tom tat.
# Dung tu thu muc 03_sim:   bash run_all_configs.sh
# Khong sua makefile: cau hinh duoc chon qua bien XRUN (+define+M4_CONFIG=n).
cd "$(dirname "$0")"
make filelist > /dev/null
mkdir -p results
for c in 1 2 3 4 5; do
  for t in ISA_TEST MCU_TEST; do
    make sim TEST=$t WAVE=NONE XRUN="xrun +define+M4_CONFIG=$c" > results/${t}_cfg$c.log 2>&1
    s=$(grep -E "Check groups passed|^IPC|Mispredictions|Prediction accuracy|STALL|TIMEOUT" results/${t}_cfg$c.log | tr -s ' ' | tr '\n' ' ')
    echo "cfg $c  $t : $s"
  done
done | tee results/summary.txt
