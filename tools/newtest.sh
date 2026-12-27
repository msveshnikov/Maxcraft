#!/bin/bash
# Rules of the second stage, groups at the same time: tools/newtest.sh [group ...]
cd "$(dirname "$0")/.."; GD="${GODOT:-/c/My-progs/Godot/Godot_v4.8-stable_win64.exe}"
printf '%s\n' ${@:-data ally study carry bunker air laying orbital research weather cold walls follow three hunt landing passes gate} | xargs -P 4 -I{} sh -c 'timeout 80 "$0" --headless --path . -s tests/new_test.gd -- {} 2>&1 | grep -E "  ok|FAIL|SCRIPT ERROR|Parse|   at: .*res:" | sed "s/^/{}: /"' "$GD"
