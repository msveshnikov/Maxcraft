#!/bin/bash
# When the bot comes to a player who only mines: tools/newbie.sh
cd "$(dirname "$0")/.."; GD="${GODOT:-/c/My-progs/Godot/Godot_v4.8-stable_win64.exe}"
for l in easy normal hard; do for f in corp col; do for s in 1 5; do echo "$s $l $f"; done; done; done | xargs -P 4 -L1 timeout 85 "$GD" --headless --path . -s tests/newbie.gd -- 2>&1 | grep -E "NEW|SCRIPT|ERROR" | sort
