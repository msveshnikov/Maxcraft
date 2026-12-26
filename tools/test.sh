#!/bin/bash
# Self-tests, at the same time: tools/test.sh "touch --touch" "mouse" "match --seed=11"   (logs in renders/logs)
cd "$(dirname "$0")/.."; GD="${GODOT:-/c/My-progs/Godot/Godot_v4.8-stable_win64.exe}"; mkdir -p renders/logs
for t in "$@"; do set -- $t; n=$1; shift
  (timeout 85 "$GD" --path . --rendering-method ${GDR:-gl_compatibility} --resolution ${RES:-1280x720} -- --autotest=$n "$@" --clean 2>&1 | grep -vE "^$|Godot Engine|OpenGL|leaked|Pages in use|PagedAlloc|Unreferenced|string_name|object.cpp|still in use|resource.cpp" | head -60 > "renders/logs/$n$(echo "$*" | grep -oE "(part|seed|map)=[a-z0-9]+" | sed -E "s/[a-z]+=/_/" | tr -d "\n").log") & done; wait
for t in "$@"; do :; done; for f in renders/logs/*.log; do echo "== $f"; cat "$f"; grep -q "SCRIPT ERROR" "$f" && echo "RESULT FAILED: script error"; done
