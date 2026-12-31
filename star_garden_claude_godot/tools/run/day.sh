#!/bin/bash
# day.sh <이름> <봇 수> [추가 인자]  -> work/bal/day_<이름>.csv
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; mkdir -p work; mkdir -p work/bal
O=$1; N=$2; shift 2
rm -f work/bal/day_$O.*.part
for i in $(seq 0 $((N-1))); do
  (timeout 3000 tools/godot/Godot_v4.8-stable_win64_console.exe --headless --path game --script res://tools/day.gd -- player=$i "$@" 2>&1 | grep -E --line-buffered "^[CMW],|ERROR" > work/bal/day_$O.$i.part) &
  while [ $(jobs -r | wc -l) -ge ${J:-11} ]; do sleep .4; done
done; wait
cat work/bal/day_$O.*.part > work/bal/day_$O.csv; rm -f work/bal/day_$O.*.part; wc -l work/bal/day_$O.csv
