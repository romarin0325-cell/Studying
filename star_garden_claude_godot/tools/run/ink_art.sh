#!/bin/bash
# 그림이 바뀌는 화면의 글자 대비: 스테이지 18곳의 출격 준비, 픽업 12종, 기억 그림 42점, 결과 화면 여섯
# ink_art.sh <bright|night> <크기> <출력>
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; mkdir -p work
B=$1; S=$2; O=$3; [ "$B" = night ] && B=""; mkdir -p work/$O; W="wait:36"
IDS=($(python -X utf8 -c "import json;print(' '.join(h['id'] for h in json.load(open('game/content/companions.json',encoding='utf-8'))))"))
one(){ k=$1; shift
timeout 500 tools/godot/Godot_v4.8-stable_win64_console.exe --disable-vsync --max-fps 60 --path ${GAME:-game} --resolution $S --position -5600,-4400 --audio-driver Dummy --script res://tools/legibility.gd -- profile=late size=$S out="$HERE/work/$O" $B "$@" inksum > work/$O/$k.log 2>&1; }
P=(go:adventure $W); for n in $(seq 1 18); do P+=("+prepare:{\"mode\":\"main\",\"stage\":$n}" $W "ink:prep_$n" back); done
U=(go:summon $W); for n in $(seq 1 12); do U+=(hours:2 go:home wait:8 go:summon $W "ink:summon_$n"); done
memo(){ L=(go:library $W); for h in "$@"; do L+=("+memory:{\"id\":\"$h\"}" $W "ink:memory_$h" back); done; }
one prepare "${P[@]}" & one summon "${U[@]}" & (memo "${IDS[@]:0:21}"; one memory1 "${L[@]}") & (memo "${IDS[@]:21}"; one memory2 "${L[@]}") & wait
won(){ one won_$1 "deck:$1,star_boy,joker,underdog,mushroom_king" stage:1 "board:$1*5" wait:420 settle:won wait:150 "ink:won_$1"; }
won snow_rabbit & won sunflower & won aurora & wait; won behemoth & won guardian & won siren & wait
grep -hE "SCRIPT ERROR|MISSING" work/$O/*.log | sort | uniq -c
grep -h "INKLOW\|INKPART|INKCOVER\|INKHIT \|INKEDGE " work/$O/*.log | sort
grep -h "INKSUM" work/$O/*.log | python -X utf8 -c "
import sys,re
t=[0,0,0,0]
for l in sys.stdin:
    v=[int(x) for x in re.findall(r'(\d+)개',l)]
    t=[a+b for a,b in zip(t,v)]
print('$O 합계 글자 %d · 기준 미달 %d · 3.0 미만 %d · 일부만 묻힘 %d'%tuple(t))"
