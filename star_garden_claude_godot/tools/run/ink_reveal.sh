#!/bin/bash
# 소환 연출이 끝난 순간의 글자 대비, 동료 42명과 유물 전부: ink_reveal.sh <bright|night> <크기> <출력>
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; mkdir -p work
G=${GAME:-game}; B=$1; S=$2; O=$3; [ "$B" = night ] && B=""; mkdir -p work/$O
mapfile -t OPS < <(python -X utf8 -c "
import json
h=json.load(open('$G/content/companions.json',encoding='utf-8')); r=json.load(open('$G/content/relics.json',encoding='utf-8'))
def ids(d):
    d=next((d[k] for k in ('HEROES','heroes','RELICS','relics') if isinstance(d,dict) and k in d),d)
    return list(d) if isinstance(d,dict) else [x['id'] for x in d]
for b,l in (('normal',ids(h)),('relic',ids(r))):
    for i,k in enumerate(l): print('+reveal:'+json.dumps({'banner':b,'items':[{'id':k,'fresh':i%2==0}],'cost':0},separators=(',',':'))+'|'+k)" | tr -d '\r')
one(){ n=$1; shift; Q=(go:summon wait:30); for o in "$@"; do Q+=("${o%|*}" wait:260 "ink:${o##*|}" back wait:6); done
timeout 900 tools/godot/Godot_v4.8-stable_win64_console.exe --disable-vsync --max-fps 60 --path $G --resolution $S --position -5600,-4400 --audio-driver Dummy --script res://tools/legibility.gd -- profile=mid size=$S out="$HERE/work/$O" $B "${Q[@]}" inksum > work/$O/$n.log 2>&1; }
N=${#OPS[@]}; K=$(( (N+3)/4 )); for i in 0 1 2 3; do one $i "${OPS[@]:i*K:K}" & done; wait
grep -hE "INKHIT |INKEDGE |INKLOW|INKPART|INKCOVER|SCRIPT ERROR|MISSING" work/$O/*.log | sort -u
echo "연출 $N"; grep -h "INKSUM" work/$O/*.log | python -X utf8 -c "
import sys,re
t=[0,0,0,0]
for l in sys.stdin:
    v=[int(x) for x in re.findall(r'(\d+)개',l)]
    t=[a+b for a,b in zip(t,v)]
print('$O 합계 글자 %d · 기준 미달 %d · 3.0 미만 %d · 일부만 묻힘 %d'%tuple(t))"
