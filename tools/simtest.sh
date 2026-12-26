#!/bin/bash
# Rules of the match, groups at the same time: tools/simtest.sh [group ...]
cd "$(dirname "$0")/.."; GD="${GODOT:-/c/My-progs/Godot/Godot_v4.8-stable_win64.exe}"
printf '%s\n' ${@:-group march fight mining build_corp build_col energy stealth tunnel fog snapshot win} | xargs -P 4 -I{} sh -c '"$0" --headless --path . -s tests/sim_test.gd -- {} 2>&1 | grep -E "  ok|FAIL|SCRIPT ERROR|   at: .*res:|tick:" | sed "s/^/{}: /"' "$GD" | grep -vE "${QUIET:+  ok}${QUIET:-^\$}"
