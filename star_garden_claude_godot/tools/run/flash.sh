#!/bin/bash
# 필살기를 찍어 번쩍임을 잰다: flash.sh <bright|night> <인물…|dream>   (GAME=…로 판본 선택)
# 영상은 work/flash/<bright|night>/<인물>.mp4에 남는다. 잣대는 flash.py에 적혀 있다.
cd "$(dirname "${BASH_SOURCE[0]}")/../.."; HERE="$(pwd -W 2>/dev/null || pwd)"; G=${GAME:-game}; TH=$1; shift
FF=work/ffmpeg.exe; [ -e $FF ] || FF=ffmpeg; OUT=work/flash/$TH; mkdir -p $OUT
[ -e $G/override.cfg ] && { echo "이미 찍는 중: $G/override.cfg"; exit 1; }
printf '[display]\nwindow/size/viewport_width=540\nwindow/size/viewport_height=900\nwindow/size/window_width_override=540\nwindow/size/window_height_override=900\n' > $G/override.cfg
trap 'rm -f $G/override.cfg' EXIT
OPS=(); for h in "$@"; do L=4.2; case $h in gold_dragon) L=6.2;; dream|galaxy_whale|time_ruler) L=4.8;; esac; OPS+=("film:$h:$L"); done
timeout ${T:-560} tools/godot/Godot_v4.8-stable_win64_console.exe --path $G --resolution 540x900 --position -5600,-4400 --write-movie "$HERE/$OUT/all.avi" --fixed-fps 30 --script res://tools/shots.gd -- profile=mid size=540x900 out="$HERE/$OUT/all" $([ $TH = bright ] && echo bright) "${OPS[@]}" > $OUT/all.log 2>&1
grep -E "SCRIPT ERROR|SHOTS" $OUT/all.log
grep "^FILM" $OUT/all.log | tr -d '\r' | while read _ n a b; do
  $FF -hide_banner -loglevel error -y -ss $(awk "BEGIN{print $a/30}") -t $(awk "BEGIN{print ($b-$a)/30}") -i $OUT/all.avi -vf "crop=540:640:0:0,scale=486:-2:flags=lanczos" -c:v libx264 -crf 20 -preset fast -pix_fmt yuv420p -an $OUT/$n.mp4 </dev/null
done
python -X utf8 tools/run/flash.py "$OUT/*.mp4" spot; python -X utf8 tools/run/flash.py "$OUT/*.mp4" area
