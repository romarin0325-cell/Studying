#!/bin/bash
# 동료 42명의 상세 창과 인연 창 글자 대비: ink_heroes.sh <bright|night> <크기> <출력>
# 그림이 밝은 동료에서만 이름이 묻히는 일이 있어 한 명으로 대신하지 않는다.
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; mkdir -p work
B=$1; S=$2; O=$3; [ "$B" = night ] && B=""; mkdir -p work/$O; W="wait:36"
IDS=($(python -X utf8 -c "import json;print(' '.join(h['id'] for h in json.load(open('game/content/companions.json',encoding='utf-8'))))"))
one(){ k=$1; shift
timeout 500 tools/godot/Godot_v4.8-stable_win64_console.exe --disable-vsync --max-fps 60 --path ${GAME:-game} --resolution $S --position -5600,-4400 --audio-driver Dummy --script res://tools/legibility.gd -- profile=late size=$S out="$HERE/work/$O" $B "$@" inksum > work/$O/$k.log 2>&1; }
run(){ k=$1; shift; L=(go:collection $W); for h in "$@"; do L+=("+hero:{\"id\":\"$h\"}" $W "ink:hero_$h" back "+bond:{\"id\":\"$h\"}" $W "ink:bond_$h" back); done; one $k "${L[@]}"; }
run 1 ${IDS[@]:0:11} & run 2 ${IDS[@]:11:11} & run 3 ${IDS[@]:22:10} & run 4 ${IDS[@]:32:10} & wait
grep -hE "SCRIPT ERROR|MISSING" work/$O/*.log | sort | uniq -c
grep -h "INKLOW\|INKPART|INKCOVER\|INKHIT \|INKEDGE " work/$O/*.log | sort
grep -h "INKSUM" work/$O/*.log | python -X utf8 -c "
import sys,re
t=[0,0,0,0]
for l in sys.stdin:
    v=[int(x) for x in re.findall(r'(\d+)개',l)]
    t=[a+b for a,b in zip(t,v)]
print('$O 합계 글자 %d · 기준 미달 %d · 3.0 미만 %d · 일부만 묻힘 %d'%tuple(t))"
