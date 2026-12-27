#!/bin/bash
# Films the shots into build/trailer/film, four at a time: tools/trailer/shoot.sh [fps] [lines of the list, a regular expression]
# tools/trailer/shoot.sh 5 "^corp" is a quick look. Without a screen (Linux) it needs xvfb-run.
cd "$(dirname "$0")/../.."; export GD="${GODOT:-/c/My-progs/Godot/Godot_v4.8-stable_win64.exe}" FPS=${1:-60} W="$PWD/build/trailer"; mkdir -p "$W/film"
export RUN=""; [ "$(uname)" = Linux ] && [ -z "$DISPLAY" ] && RUN="xvfb-run -a -s '-screen 0 2000x2000x24'"
# The movie writer takes the size of the frame only from the settings, so every size gets a copy of the project with its own override.cfg.
set_of() { local d="$W/$1x$2"; mkdir -p "$d"; for f in assets data locale scenes scripts shaders tests .godot project.godot icon.png icon.svg; do [ -e "$f" ] && cp -ru "$f" "$d/"; done
  printf '[display]\nwindow/size/window_width_override=%s\nwindow/size/window_height_override=%s\n[editor]\nmovie_writer/video_quality=0.97\nmovie_writer/mix_rate=48000\n' $1 $2 > "$d/override.cfg"; }
one() { o=$1; size=$2; n=$3; d=$4; shift 4
  eval $RUN '"$GD"' --path '"$W/$size"' --rendering-method mobile --fixed-fps $FPS --disable-vsync --write-movie '"$W/film/$o.avi"' -- --trailer --clean --aa=2 --shot=$n --dur=$d '"$@"' '> "$W/film/$o.log" 2>&1'
  grep -qE "^CUT" "$W/film/$o.log" && ! grep -q "SCRIPT ERROR" "$W/film/$o.log" && echo "  ok $o" || echo "FAIL $o, see build/trailer/film/$o.log"; }
export -f one
LIST=$(for x in "end 6.2" "final 4.65" "drop 4.75" "face 4.65" "mars 4.65" "art 2.35" "tunnel 2.35" "corp 2.35" "ally 2.35" "buggy 2.35" "dig 2.35" "mech 1.2" "tank 1.2" "sniper 1.2" "mines 1.2" "bomb 1.2"; do
  set -- $x; echo "$1 1920x1080 $1 $2 --lang=en"; echo "$1_v 1080x1920 $1 $2 --lang=en --tall"; done
for l in ru en; do echo "hud_$l 1920x1080 hud 2.35 --lang=$l"; echo "hudq_$l 1440x1080 hud 2.35 --lang=$l"; echo "phone_$l 1600x720 phone 2.35 --lang=$l --touch"; done)
LIST=$(echo "$LIST" | grep -E "${2:-.}")
for s in $(echo "$LIST" | cut -d' ' -f2 | sort -u); do set_of ${s/x/ }; done
echo "$LIST" | xargs -P ${JOBS:-4} -L 1 bash -c 'one "$@"' _
