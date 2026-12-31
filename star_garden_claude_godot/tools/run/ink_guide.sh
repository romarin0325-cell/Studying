#!/bin/bash
# 처음 하는 사람의 길잡이와, 새 계정·다 깬 계정의 주요 화면 글자 대비: ink_guide.sh <bright|night> <크기> <출력>
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; mkdir -p work
G=${GAME:-game}; B=$1; S=$2; O=$3; [ "$B" = night ] && B=""; mkdir -p work/$O
W="wait:50"
P=(go:home $W ink:home go:adventure $W ink:adventure go:collection $W ink:collection go:summon $W ink:summon go:garden $W ink:garden)
L=("${P[@]}" go:library $W ink:library 'go:adventure:{"mode":"monthly"}' $W ink:monthly 'go:adventure:{"mode":"weekly"}' $W ink:weekly '+prepare:{"stage":36,"mode":"main"}' $W ink:prepare back)
one(){ n=$1; pr=$2; shift 2
timeout 500 tools/godot/Godot_v4.8-stable_win64_console.exe --disable-vsync --max-fps 60 --path $G --resolution $S --position -5600,-4400 --audio-driver Dummy --script res://tools/legibility.gd -- profile=$pr size=$S out="$HERE/work/$O" $B "$@" inksum > work/$O/$n.log 2>&1; }
one 1 fresh probe:on guide:60:g:4 & one 2 early "${P[@]}" & one 3 late "${L[@]}" & wait
grep -hE "INKHIT |INKEDGE |INKLOW|INKPART|INKCOVER|SCRIPT ERROR|MISSING|GUIDE stuck" work/$O/*.log | sort -u
echo "길잡이 단계 $(grep -c '^INK ' work/$O/1.log)"; grep -h "INKSUM" work/$O/*.log | python -X utf8 -c "
import sys,re
t=[0,0,0,0]
for l in sys.stdin:
    v=[int(x) for x in re.findall(r'(\d+)개',l)]
    t=[a+b for a,b in zip(t,v)]
print('$O 합계 글자 %d · 기준 미달 %d · 3.0 미만 %d · 일부만 묻힘 %d'%tuple(t))"
