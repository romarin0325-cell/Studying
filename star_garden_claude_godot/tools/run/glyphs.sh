#!/bin/bash
# 화면을 돌며 새겨진 글자를 모아 game/content/glyphs.json을 다시 만든다
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; mkdir -p work
tour(){ # out profile size theme
  local b=""; [ "$4" = bright ] && b=bright
  T=300 bash tools/run/shoot.sh "glyphs/$1" $2 $3 $b noprime go:home wait:30 glyphdump:00_home \
   go:adventure wait:20 'go:adventure:{"mode":"weekly"}' wait:12 'go:adventure:{"mode":"monthly"}' wait:12 'go:adventure:{"mode":"oath"}' wait:12 glyphdump:01_adventure \
   go:home wait:10 '+prepare:{"stage":12,"mode":"main"}' wait:20 close '+formation' wait:20 close '+prepare:{"stage":18,"mode":"main"}' wait:12 close glyphdump:02_prepare \
   go:collection wait:20 'go:collection:{"tab":"relic"}' wait:12 'go:collection:{"tab":"album"}' wait:12 '+hero:{"id":"queen"}' wait:12 close '+hero:{"id":"rumi"}' wait:12 close '+bond:{"id":"rumi"}' wait:12 close glyphdump:03_collection \
   go:summon wait:20 'go:summon:{"banner":"season"}' wait:12 'go:summon:{"banner":"relic"}' wait:12 glyphdump:04_summon \
   go:garden wait:20 'go:garden:{"tab":"dawn"}' wait:12 glyphdump:05_garden \
   go:library wait:20 glyphdump:06_library \
   go:home wait:12 '+daily' wait:12 close '+sprout' wait:12 close '+settings' wait:12 close glyphdump:07_sheets \
   deck:zeke,rumi,jasmine,queen,flame_sage stage:12 'board:zeke*3,rumi*2,jasmine*2,queen*3,flame_sage*2' wait:240 pick:queen wait:20 tap:deselect wait:10 ult:zeke:1.0 foe:thor wait:60 tap:pause wait:20 tap:resume glyphdump:08_battle \
   settle:won wait:90 glyphdump:09_result > /dev/null
  grep -c "SCRIPT ERROR" work/glyphs/$1.log | sed "s/^/$1 스크립트 오류 /"; grep "GLYPHDUMP\|FAILED\|MISSING" work/glyphs/$1.log | head -5
}
for v in "w_mid mid 1382x864 bright" "w_early early 1382x864 bright" "w_night late 1382x864 night"; do tour $v & done; wait
for v in "m_mid mid 430x932 bright" "m_early early 430x932 bright" "m_night late 430x932 night"; do tour $v & done; wait
python -X utf8 tools/glyphs.py wide=work/glyphs/w_mid,work/glyphs/w_early,work/glyphs/w_night tall=work/glyphs/m_mid,work/glyphs/m_early,work/glyphs/m_night
