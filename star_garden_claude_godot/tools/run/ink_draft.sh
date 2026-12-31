#!/bin/bash
# 드래프트에서 동료를 고르는 화면, 타이틀, 기록 복원 창의 글자 대비: ink_draft.sh <bright|night> <크기> <출력>
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; mkdir -p work
G=${GAME:-game}; B=$1; S=$2; O=$3; [ "$B" = night ] && B=""; mkdir -p work/$O
timeout 300 tools/godot/Godot_v4.8-stable_win64_console.exe --disable-vsync --max-fps 60 --path $G --resolution $S --position -5600,-4400 --audio-driver Dummy --script res://tools/legibility.gd -- profile=late size=$S out="$HERE/work/$O" $B '+settings' wait:30 restore ink:restore back back 'begin:{"mode":"weekly","tier":"easy"}' wait:90 probe:on guide:3:g:4 probe:off key:1 wait:110 ink:draft2 key:2 wait:110 ink:draft3 go:home wait:30 '+splash' wait:200 ink:title inksum > work/$O/1.log 2>&1
grep -hE "INKHIT |INKEDGE |INKLOW|INKPART|INKCOVER|SCRIPT ERROR|MISSING" work/$O/1.log | sort -u
grep -h "INKSUM" work/$O/1.log
