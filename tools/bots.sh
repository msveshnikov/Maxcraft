#!/bin/bash
# Bot matches without graphics, four at a time: tools/bots.sh <first seed> <last seed> [level0] [level1] [corp+col+ally]
cd "$(dirname "$0")/.."; GD="${GODOT:-/c/My-progs/Godot/Godot_v4.8-stable_win64.exe}"
seq $1 $2 | xargs -P 4 -I{} timeout 90 "$GD" --headless --path . -s tests/bots.gd -- {} 25 ${3:-normal} ${4:-normal} ${5:-corp+col} 2>&1 | grep -E "CSV|SCRIPT ERROR|   at: .*res:" | sort | uniq -c | cut -c1-150
