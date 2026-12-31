#!/bin/bash
# usage: flow.sh <outdir-name> <profile> <size> [bright] [reduced] t:이름...
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; mkdir -p work
OUT="$HERE/work/$1"; PR=$2; SZ=$3; shift 3
mkdir -p "work/$(dirname "$1")" 2>/dev/null
timeout ${T:-400} tools/godot/Godot_v4.8-stable_win64_console.exe --disable-vsync --max-fps 60 --path "${GAME:-game}" --resolution $SZ --position -5600,-4400 --audio-driver Dummy --script res://tools/flow_check.gd -- profile=$PR size=$SZ out="$OUT" "$@" > "$OUT.log" 2>&1
grep -E "^PASS|^FAIL|^MISSING|SCRIPT ERROR|ERROR|^쪽|SHOTS done|at: " "$OUT.log" | grep -v -E "RID allocations|Pages in use|paged_alloc" | cut -c1-900
python tools/run/half.py "$OUT"
