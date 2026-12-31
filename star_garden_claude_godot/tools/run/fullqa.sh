#!/bin/bash
# 마감 전 전체 점검. fullqa.sh <이름>  → work/<이름>.txt에 한 줄씩 결과를 남긴다.
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; mkdir -p work
N=$1; R=work/$N.txt; : > $R
G=tools/godot/Godot_v4.8-stable_win64_console.exe
say(){ echo "$*" >> $R; }
say "== 가져오기·셰이더·문법"; bash tools/run/check.sh >> $R 2>&1
say "== 문구 서식"; python -X utf8 tools/run/fmtscan.py >> $R 2>&1
say "== 전투 규칙 기준값"; timeout 500 $G --headless --path game --script res://tools/modes_digest.gd 2>&1 | grep -E "^D |ERROR" > work/$N.digest; diff -q tools/run/modes_before.txt work/$N.digest >/dev/null && say "SAME" || say "DIFF"; grep -c "^D " work/$N.digest >> $R
say "== 골드 예상"; timeout 300 $G --headless --path game --script res://tools/forecast_check.gd 2>&1 | grep -E "wrong|ERROR|FAIL" | tail -3 >> $R
say "== 자료 목록"; timeout 300 $G --headless --path game --script res://tools/catalog_check.gd 2>&1 | grep -vE "^ *at:|WARNING|^$|Godot Engine|RID|Paged|BUG" | tail -4 >> $R
say "== 출시 점검"; timeout 300 $G --headless --path game --script res://tools/check_release.gd 2>&1 | grep -vE "^ *at:|WARNING|^$|Godot Engine|RID|Paged|BUG" | tail -4 >> $R
say "== 도감 합본"; timeout 300 $G --headless --path game --script res://tools/rebuild_art.gd -- --check 2>&1 | grep -vE "^ *at:|WARNING|^$|Godot Engine|RID|Paged|BUG" | tail -3 >> $R
say "== 음악 반복"; timeout 300 $G --headless --path game --script res://tools/loop_check.gd 2>&1 | grep -vE "^ *at:|WARNING|^$|Godot Engine|RID|Paged|BUG" | tail -14 >> $R
for S in 390x844 1280x800; do say "== 조작 점검 $S"; timeout 300 $G --path game --resolution $S --position -5600,-4400 --audio-driver Dummy --script res://tools/check_controls.gd 2>&1 | grep -vE "^ *at:|WARNING|^$|Godot Engine|Vulkan|RID|Paged|BUG" | tail -4 >> $R; done
say "끝"
