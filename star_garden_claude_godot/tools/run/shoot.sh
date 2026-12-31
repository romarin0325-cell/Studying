#!/bin/bash
# usage: shoot.sh <outdir-name> <profile> <size> [flags/ops...]
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; mkdir -p work
OUT="$HERE/work/$1"; PR=$2; SZ=$3; shift 3; mkdir -p "$(dirname "$OUT")"
G=${GAME:-game}
timeout ${T:-240} tools/godot/Godot_v4.8-stable_win64_console.exe --disable-vsync --max-fps 60 --path $G --resolution $SZ --position -5600,-4400 --audio-driver Dummy --script res://tools/shots.gd -- profile=$PR size=$SZ out="$OUT" "$@" > "$OUT.log" 2>&1
grep -v -E "^Godot Engine|^Vulkan|^$|^SHOT |BUG: Unref|core/string/string_name|RID allocations|NavMesh|Pages in use|paged_alloc|Thread object|wait_to_finish|core/os/thread" "$OUT.log" | head -${N:-14}
python tools/run/half.py "$OUT"
