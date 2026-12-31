#!/bin/bash
# 알림, 전투 안내, 소환 결과 창의 글자 대비: ink_notices.sh <bright|night> <크기> <출력>
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; mkdir -p work
G=${GAME:-game}; B=$1; S=$2; O=$3; [ "$B" = night ] && B=""; mkdir -p work/$O
W="wait:45"
A1=(go:home $W '+season_news' $W ink:season_news back '+arrival:{"part":true,"unlocked":["santa"]}' wait:120 ink:arrival back '+arrival:{"part":false,"unlocked":["santa"]}' wait:120 ink:arrival2 back '+exit' $W ink:exit back)
A2=(go:home $W)
for k in garden library relic draft dispatch season monthly request event; do A2+=("+news:{\"ids\":[\"$k\"]}" $W ink:news_$k back); done
HI='{"banner":"normal","items":[{"id":"queen","fresh":true},{"id":"santa","fresh":false},{"id":"flame_sage","fresh":false},{"id":"rumi","fresh":true},{"id":"star_boy","fresh":false},{"id":"joker","fresh":false},{"id":"doom","fresh":true},{"id":"guardian","fresh":false},{"id":"zeke","fresh":false},{"id":"phantom","fresh":true}],"cost":0}'
RI='{"banner":"relic","items":[{"id":"phoenix","fresh":true},{"id":"royal_crown","fresh":false},{"id":"hourglass","fresh":false},{"id":"orbit","fresh":true},{"id":"amulet","fresh":false},{"id":"frost","fresh":false},{"id":"alchemy","fresh":true},{"id":"sprout","fresh":false},{"id":"crown","fresh":false},{"id":"gift_ribbon","fresh":true}],"cost":0}'
A3=(go:summon $W "+reveal:$HI" $W tap:skip wait:150 ink:reveal back "+reveal:$RI" $W tap:skip wait:150 ink:reveal_r back)
A4=(deck:zeke,rumi,jasmine,queen,flame_sage stage:12 'board:zeke*3,rumi*2,jasmine*2,queen*3,flame_sage*2' wait:170 pick:queen wait:16 tap:unit_info $W ink:unit_info back tap:skill_info $W ink:skill_info back tap:deselect wait:10 tap:training $W ink:training back tap:boss_status $W ink:intel back '+status:{"id":"expose"}' $W ink:status back tap:pause $W ink:pause tap:leave $W ink:leave)
A5=(deck:zeke,rumi,jasmine,queen,flame_sage stage:12 'board:zeke*3,rumi*2,jasmine*2,queen*3,flame_sage*2' health:4 gold:0 auto:1 wait:170 ink:weak gold:9999 star:999 wait:20 ink:rich foe:thor wait:50 health:2 wait:16 ink:weak_boss)
FIGHT=(deck:zeke,rumi,jasmine,queen,flame_sage stage:12 'board:zeke*3,rumi*2,jasmine*2,queen*3,flame_sage*2' wait:150)
A6=("${FIGHT[@]}" probe:on mark:arrival:0.6,1.1 mark:alert:0.35,0.8 mark:leak:0.2,0.6 mark:crown5:0.5,1.1 mark:crown6:0.5,1.1 probe:off foe:thor)
for k in seal stun1 storm judgement thunder shuffle; do A6+=("warn:$k:4" wait:12 "ink:warn_$k"); done
A6+=(warn:stun1:1.2 wait:20 ink:warn_urgent)
A7=("${FIGHT[@]}" probe:on mark:win:0.6,1.3)
A8=("${FIGHT[@]}" probe:on mark:perfect:0.6,1.3)
A9=("${FIGHT[@]}" probe:on mark:lose:0.6,1.3)
one(){ n=$1; shift
timeout 300 tools/godot/Godot_v4.8-stable_win64_console.exe --disable-vsync --max-fps 60 --path $G --resolution $S --position -5600,-4400 --audio-driver Dummy --script res://tools/legibility.gd -- profile=mid size=$S out="$HERE/work/$O" $B "$@" inksum > work/$O/$n.log 2>&1; }
one 1 "${A1[@]}" & one 2 "${A2[@]}" & wait; one 3 "${A3[@]}" & one 4 "${A4[@]}" & one 5 "${A5[@]}" & wait; one 6 "${A6[@]}" & one 7 "${A7[@]}" & one 8 "${A8[@]}" & one 9 "${A9[@]}" & wait
grep -hE "INKHIT |INKEDGE |INKLOW|INKPART|INKCOVER|SCRIPT ERROR|MISSING" work/$O/*.log | sort -u
grep -h "INKSUM" work/$O/*.log | python -X utf8 -c "
import sys,re
t=[0,0,0,0]
for l in sys.stdin:
    v=[int(x) for x in re.findall(r'(\d+)개',l)]
    t=[a+b for a,b in zip(t,v)]
print('$O 합계 글자 %d · 기준 미달 %d · 3.0 미만 %d · 일부만 묻힘 %d'%tuple(t))"
