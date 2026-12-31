#!/bin/bash
# 보조 창의 글자 대비: inks.sh <c|a> <bright|night> <크기> <출력>
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; mkdir -p work
G=${GAME:-game}; [ "$1" = a ] && G=work/astra_src/game && cp game/tools/legibility.gd work/astra_src/game/tools/legibility.gd
B=$2; S=$3; O=$4; [ "$B" = night ] && B=""; mkdir -p work/$O
W="wait:40"
A1=(go:home $W '+sprout' $W ink:sprout back '+daily' $W ink:daily back '+settings' $W ink:settings back '+controls' $W ink:controls back '+copies' $W ink:copies back '+credits' $W ink:credits back '+ur' $W ink:ur back)
A2=(go:adventure $W '+records' $W ink:records back '+rules:{"mode":"oath","tier":"easy"}' $W ink:rules back '+glossary' $W ink:glossary back '+part:{"part":2}' $W ink:part back '+prepare:{"mode":"weekly","tier":"easy"}' $W ink:prep_w back '+prepare:{"mode":"monthly","tier":"easy"}' $W ink:prep_m back)
A3=(go:collection $W '+hero:{"id":"zeke"}' $W ink:hero back '+relic:{"id":"hourglass"}' $W ink:relic back '+partners' $W ink:partners back '+bond:{"id":"zeke"}' $W ink:bond back '+request:{"id":"star_boy-1"}' $W ink:request back '+forms:{"id":"joker"}' $W ink:forms back)
A4=(go:summon $W '+history' $W ink:history back '+late' $W ink:late back go:garden $W '+dispatch' $W ink:dispatch back '+substitute:{"tab":"hero","id":"doom","members":["zeke","rumi","jasmine","queen","flame_sage"]}' $W ink:substitute back)
A5=('go:adventure:{"mode":"oath"}' $W ink:t_oath '+oath_prepare:{"mode":"oath","tier":"easy"}' $W ink:oath_prepare back '+twin_party:{"mode":"twin","tier":"easy"}' $W ink:twin_party back)
one(){ n=$1; shift
timeout 300 tools/godot/Godot_v4.8-stable_win64_console.exe --disable-vsync --max-fps 60 --path $G --resolution $S --position -5600,-4400 --audio-driver Dummy --script res://tools/legibility.gd -- profile=mid size=$S out="$HERE/work/$O" $B "$@" inksum > work/$O/$n.log 2>&1; }
one 1 "${A1[@]}" & one 2 "${A2[@]}" & one 3 "${A3[@]}" & wait; one 4 "${A4[@]}" & one 5 "${A5[@]}" & wait
grep -hE "INKHIT |INKEDGE |SCRIPT ERROR|MISSING" work/$O/*.log
grep -h "INKSUM" work/$O/*.log | python -X utf8 -c "
import sys,re
t=[0,0,0,0]
for l in sys.stdin:
    v=[int(x) for x in re.findall(r'(\d+)개',l)]
    t=[a+b for a,b in zip(t,v)]
print('$O 합계 글자 %d · 기준 미달 %d · 3.0 미만 %d · 일부만 묻힘 %d'%tuple(t))"
