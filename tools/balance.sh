#!/bin/bash
# Balance of the three sides: [MAP=mariner] tools/balance.sh <first seed> <last seed>   (JOBS=6 matches at a time, table renders/logs/balance.csv)
cd "$(dirname "$0")/.."; GD="${GODOT:-/c/My-progs/Godot/Godot_v4.8-stable_win64.exe}"
for s in $(seq $1 $2); do for p in corp+col corp+ally ally+col; do echo "$s $p"; done; done | xargs -P ${JOBS:-6} -L1 sh -c 'timeout 100 "$0" --headless --path . -s tests/bots.gd -- $1 25 normal normal $2 2>&1 | grep -E "CSV|SCRIPT ERROR|   at: .*res:" | sed "s/^/$2 /"' "$GD" > renders/logs/balance.log
cut -c1-110 renders/logs/balance.log | sort; for p in corp+col corp+ally ally+col; do echo "$p: $(grep "^$p" renders/logs/balance.log | cut -d, -f4 | sort | uniq -c | tr '\n' ' ')"; done
(echo "sides,map,seed,winner,minutes,level1,level2,most units,ms per tick,worst tick,made"; grep CSV renders/logs/balance.log | sort | sed 's/ CSV,/,/; s/,most /,/; s/tick //; s/ ms,worst /,/; s/ ms,/,/') > renders/logs/balance.csv
