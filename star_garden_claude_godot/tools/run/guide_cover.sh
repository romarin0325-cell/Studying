#!/bin/bash
# 길잡이 말풍선이 가리키는 단추를 가리는지: guide_cover.sh <출력>  (처음 하는 사람의 길잡이, 나중에 열리는 안내, 드래프트 안내를 세 크기에서)
# "가림 0%"가 아닌 줄을 본다. 별의 서재(tour_library_0)는 가리키는 그림이 화면 전체라 조금 덮는다.
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; O=$1; mkdir -p work/$O
one(){ n=$1; pr=$2; S=$3; shift 3
timeout 300 tools/godot/Godot_v4.8-stable_win64_console.exe --disable-vsync --max-fps 60 --path ${GAME:-game} --resolution $S --position -5600,-4400 --audio-driver Dummy --script res://tools/shots.gd -- profile=$pr size=$S out="$HERE/work/$O/${n}_$S" bright "$@" > work/$O/${n}_$S.log 2>&1; }
for S in 390x844 720x1280 1280x800; do one first fresh $S guide:60:g:4
one tours late $S tour:garden tour:library tour:relic tour:season tour:draft tour:monthly tour:event tour:dispatch
one draft mid $S 'begin:{"mode":"weekly","tier":"easy"}' wait:60 guide:1:d; done
grep -h "SCRIPT ERROR\|GUIDE stuck" work/$O/*.log; grep -h "GUIDEBOX" work/$O/*.log | grep -v "가림 0%"; echo "길잡이 $(cat work/$O/*.log | grep -c GUIDEBOX)단계"
