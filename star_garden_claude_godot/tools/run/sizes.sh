#!/bin/bash
# 글자 높이와 누르는 칸의 크기를 잰다: sizes.sh <출력> <프로필> <크기> [bright] 동작…  (sizes:이름 … sizesum)
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"
OUT="$HERE/work/$1"; mkdir -p "$(dirname "work/$1")"; PR=$2; SZ=$3; shift 3
timeout ${T:-300} tools/godot/Godot_v4.8-stable_win64_console.exe --disable-vsync --max-fps 90 --path ${GAME:-game} --resolution $SZ --position -5600,-4400 --audio-driver Dummy --script res://tools/sizes.gd -- profile=$PR size=$SZ out="$OUT" "$@" > "$OUT.log" 2>&1
grep -E "^TEXT|^TARGET|^SMALL|^CUT|^  작은|^MISSING|SCRIPT ERROR|SHOTS done|Parse Error" "$OUT.log" | cut -c1-230
