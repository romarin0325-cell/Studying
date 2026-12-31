#!/bin/bash
# 필살기 컷인과 이름표의 글자 대비, 동료 42명: ink_cutin.sh <bright|night> <크기> <출력>
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; mkdir -p work
G=${GAME:-game}; B=$1; S=$2; O=$3; [ "$B" = night ] && B=""; mkdir -p work/$O
mapfile -t ALL < <(python -X utf8 -c "
import json
d=json.load(open('$G/content/companions.json',encoding='utf-8')); d=d.get('HEROES',d) if isinstance(d,dict) else d
print('\n'.join(d.keys() if isinstance(d,dict) else [h['id'] for h in d]))" | tr -d '\r')
one(){ n=$1; shift; OPS=(); for h in "$@"; do OPS+=("ult:$h:0.34,0.60"); done
timeout 500 tools/godot/Godot_v4.8-stable_win64_console.exe --disable-vsync --max-fps 60 --path $G --resolution $S --position -5600,-4400 --audio-driver Dummy --script res://tools/legibility.gd -- profile=late size=$S out="$HERE/work/$O" $B probe:on "${OPS[@]}" inksum > work/$O/$n.log 2>&1; }
N=${#ALL[@]}; K=$(( (N+3)/4 )); for i in 0 1 2 3; do one $i "${ALL[@]:i*K:K}" & done; wait
grep -hE "INKLOW|INKPART|INKCOVER|SCRIPT ERROR|MISSING|begin failed" work/$O/*.log | sort -u
echo "동료 $N"; grep -h "INKSUM" work/$O/*.log | python -X utf8 -c "
import sys,re
t=[0,0,0,0]
for l in sys.stdin:
    v=[int(x) for x in re.findall(r'(\d+)개',l)]
    t=[a+b for a,b in zip(t,v)]
print('$O 합계 글자 %d · 기준 미달 %d · 3.0 미만 %d · 일부만 묻힘 %d'%tuple(t))"
