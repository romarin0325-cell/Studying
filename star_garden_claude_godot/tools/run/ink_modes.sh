#!/bin/bash
# 네 특수 모드의 화면·전투·결과와, 다른 스크립트가 열지 않는 창의 글자 대비: ink_modes.sh <bright|night> <크기> <출력>
# 창 목록은 game.gd의 SHEETS, 화면 목록은 PAGES에서 뽑았다. 새 창을 만들면 여기나 다른 ink_*.sh에 넣는다.
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; mkdir -p work
G=${GAME:-game}; B=$1; S=$2; O=$3; [ "$B" = night ] && B=""; mkdir -p work/$O
W="wait:45"
one(){ n=$1; pr=$2; shift 2
timeout 400 tools/godot/Godot_v4.8-stable_win64_console.exe --disable-vsync --max-fps 60 --path $G --resolution $S --position -5600,-4400 --audio-driver Dummy --script res://tools/legibility.gd -- profile=$pr size=$S out="$HERE/work/$O" $B "$@" inksum > work/$O/$n.log 2>&1; }
BOARD='zeke*3,rumi*2,jasmine*2,queen*3,flame_sage*2'
A1=(go:home $W '+balances:{"key":"dust"}' $W ink:bal_dust back '+balances:{"key":"dreams"}' $W ink:bal_dreams back '+dispatch_info' $W ink:dispatch_info back '+receipt:{"heroes":["queen","santa","rumi"],"dust":1240,"dreams":60}' $W ink:receipt back '+jukebox' $W ink:jukebox back '+pace' $W ink:pace back '+reset' $W ink:reset back '+recovery' $W ink:recovery back '+relic_info' $W ink:relic_info back)
for c in 0 1 2 3; do A1+=("+trail:{\"cycle\":$c}" $W ink:trail_$c back); done
A2=(go:library $W '+postcard:{"stage":18}' wait:90 ink:postcard_18 back '+postcard:{"stage":36}' wait:90 ink:postcard_36 back)
for a in ${ART:-$(ls game/art/library 2>/dev/null | grep -o '^library-[a-z0-9_-]*' | sed 's/^library-//' | sort -u)}; do A2+=("+artwork:{\"id\":\"$a\"}" $W ink:art_$a back); done
# 쌍성은 서약과 네 시간마다 번갈아 열린다. 시계를 돌려야 보인다.
A3=(hours:4 'go:adventure:{"mode":"twin"}' $W ink:twin '+twin_party:{"mode":"twin","tier":"easy","side":""}' $W ink:twin_party back '+twin_prepare:{"mode":"twin","tier":"easy","side":"left"}' $W ink:twin_left back '+twin_prepare:{"mode":"twin","tier":"easy","side":"right"}' $W ink:twin_right back)
for m in main weekly monthly oath twin; do A3+=("+rules:{\"mode\":\"$m\",\"tier\":\"easy\"}" $W ink:rules_$m back); done
A4=(deck:zeke,rumi,jasmine,queen,flame_sage stage:12 "board:$BOARD" wait:60 wave:2 wait:150 ink:reward key:1 wait:60 tap:pause wait:30 tap:leave wait:30 ink:leave tap:retire $W ink:retire back back back wait:20 tap:pause wait:30 tap:leave wait:30 tap:save_leave wait:90 ink:home_active '+active' $W ink:active back go:adventure $W ink:adventure_active)
one 1 mid "${A1[@]}" & one 2 late "${A2[@]}" & one 3 late "${A3[@]}" & one 4 mid "${A4[@]}" & wait
fight(){ m=$1; one m_$m late mode:$m wait:200 ink:$m "pick:queen" wait:20 ink:${m}_pick foe:thor wait:40 ink:${m}_boss tap:pause wait:20 ink:${m}_pause tap:resume wait:10 settle:won wait:150 ink:${m}_won; }
lost(){ m=$1; one l_$m late mode:$m wait:100 settle:lost wait:150 ink:${m}_lost; }
fight weekly & fight monthly & fight oath & fight twin & wait
lost weekly & lost monthly & lost oath & lost twin & wait
grep -hE "INKHIT |INKEDGE |INKLOW|INKPART|INKCOVER|SCRIPT ERROR|MISSING|failed" work/$O/*.log | sort -u
echo "잰 화면 $(cat work/$O/*.log | grep -c '^INK ')"; grep -h "INKSUM" work/$O/*.log | python -X utf8 -c "
import sys,re
t=[0,0,0,0]
for l in sys.stdin:
    v=[int(x) for x in re.findall(r'(\d+)개',l)]
    t=[a+b for a,b in zip(t,v)]
print('$O 합계 글자 %d · 기준 미달 %d · 3.0 미만 %d · 일부만 묻힘 %d'%tuple(t))"
