#!/bin/bash
# 글자 대비: ink.sh <c|a> <bright|night> <크기> <출력>  → work/<출력>/*.log 의 INK 줄
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; mkdir -p work
G=${GAME:-game}; [ "$1" = a ] && G=work/astra_src/game && cp game/tools/legibility.gd work/astra_src/game/tools/legibility.gd
B=$2; S=$3; O=$4; [ "$B" = night ] && B=""; mkdir -p work/$O
P1=(go:home wait:70 ink:home go:adventure wait:60 ink:adventure '+prepare:{"stage":12,"mode":"main"}' wait:40 ink:prepare back go:collection wait:50 ink:collection 'go:collection:{"tab":"relic"}' wait:50 ink:relics '+hero:{"id":"flame_sage"}' wait:40 ink:hero back '+hero:{"id":"star_boy"}' wait:40 ink:hero_c back)
P2=(go:summon wait:60 ink:summon 'go:summon:{"banner":"season"}' wait:50 ink:summon_s 'go:summon:{"banner":"relic"}' wait:50 ink:summon_r '+pity:{"banner":"normal"}' wait:20 ink:pity back '+rates:{"banner":"relic"}' wait:20 ink:rates_r back '+rates:{"banner":"normal"}' wait:20 ink:rates back)
P5=(go:garden wait:60 ink:garden go:library wait:60 ink:library '+settings' wait:30 ink:settings back 'go:adventure:{"mode":"weekly"}' wait:50 ink:weekly 'go:adventure:{"mode":"monthly"}' wait:50 ink:monthly 'go:adventure:{"mode":"twin"}' wait:50 ink:twin '+formation' wait:40 ink:formation back)
P3=(deck:zeke,rumi,jasmine,queen,flame_sage stage:12 'board:zeke*3,rumi*2,jasmine*2,queen*3,flame_sage*2' wait:170 ink:battle pick:queen wait:16 ink:queen pick:flame_sage wait:16 ink:flame foe:thor wait:40 ink:boss tap:pause wait:20 ink:pause tap:resume wait:10 settle:won wait:90 ink:win)
P4=(deck:zeke,rumi,jasmine,queen,flame_sage stage:12 'board:zeke*3,rumi*2,jasmine*2,queen*3,flame_sage*2' wait:100 settle:lost wait:120 ink:lose)
one(){ n=$1; pr=$2; shift 2
timeout 300 tools/godot/Godot_v4.8-stable_win64_console.exe --disable-vsync --max-fps 60 --path $G --resolution $S --position -5600,-4400 --audio-driver Dummy --script res://tools/legibility.gd -- profile=$pr size=$S out="$HERE/work/$O" $B "$@" inksum > work/$O/$n.log 2>&1; }
one 1 mid "${P1[@]}" & one 2 mid "${P2[@]}" & one 3 mid "${P3[@]}" & wait
one 4 mid "${P4[@]}" & one 5 mid "${P5[@]}" & wait
grep -hE "^INK |INKHIT |INKEDGE |SCRIPT ERROR|MISSING" work/$O/*.log
grep -h "INKSUM" work/$O/*.log | python -X utf8 -c "
import sys,re
t=[0,0,0,0]
for l in sys.stdin:
    v=[int(x) for x in re.findall(r'(\d+)개',l)]
    t=[a+b for a,b in zip(t,v)]
print('합계 글자 %d · 기준 미달 %d · 3.0 미만 %d · 일부만 묻힘 %d'%tuple(t))"
