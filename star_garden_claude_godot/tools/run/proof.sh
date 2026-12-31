#!/bin/bash
# 화면에 뜬 글자를 읽어 규칙을 확인한다: proof.sh <출력> <프로필> <크기> [bright] figures|heroes|words:이름 …
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; mkdir -p work
OUT="$HERE/work/$1"; mkdir -p "$(dirname "work/$1")"; PR=$2; SZ=$3; shift 3
timeout ${T:-900} tools/godot/Godot_v4.8-stable_win64_console.exe --disable-vsync --path ${GAME:-game} --resolution $SZ --position -5600,-4400 --audio-driver Dummy --script res://tools/proof.gd -- profile=$PR size=$SZ out="$OUT" "$@" > "$OUT.log" 2>&1
grep -E "^FIGURES|^HEROES|^ALLOWED|^DECIMAL|^MISSING|SCRIPT ERROR|SHOTS done|Parse Error" "$OUT.log" | cut -c1-260 | head -${N:-60}
