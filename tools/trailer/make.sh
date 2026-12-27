#!/bin/bash
# Cuts the film into a video: tools/trailer/make.sh <ru|en> <0|1 vertical>   -> build/trailer/MaxCraft_<lang>_<wide|shorts>.mp4
cd "$(dirname "$0")"; L=${1:-ru}; V=${2:-0}; W="$(cd ../..; pwd)/build/trailer"; P="$W/part_$L$V"; mkdir -p "$P"; N="MaxCraft_${L}_$([ $V = 1 ] && echo shorts || echo wide)"
python3 audio.py $L || exit 1
for i in 0 1 2 3 4 5 6 7; do a=$((i*365)); echo $a $(( i==7 ? 2916 : a+365 )) "$P/$i.mp4" $L $V; done | xargs -P ${JOBS:-4} -L 1 python3 comp.py || exit 1
for i in 0 1 2 3 4 5 6 7; do echo "file '$i.mp4'"; done > "$P/list.txt"
ffmpeg -v error -y -f concat -safe 0 -i "$P/list.txt" -i "$W/mix_$L.wav" -map 0:v -map 1:a -c:v libx264 -preset medium -b:v 15M -maxrate 24M -bufsize 30M -pix_fmt yuv420p \
  -colorspace bt709 -color_primaries bt709 -color_trc bt709 -c:a aac -b:a 320k -movflags +faststart -shortest "$W/$N.mp4" && echo "$W/$N.mp4"
