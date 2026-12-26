#!/bin/bash
# Three games in one room through a local relay with a delay: tools/nettest.sh [lag ms]   (logs renders/logs/net_*.log)
cd "$(dirname "$0")/.."; GD="${GODOT:-/c/My-progs/Godot/Godot_v4.8-stable_win64.exe}"; mkdir -p renders/logs; rm -f renders/logs/net_*
S=${SERVER:-ws://127.0.0.1:8196}     # SERVER=wss://maxims.top/maxcraft-ws tools/nettest.sh: through the real one
PORT=8196 LAG=${1:-60} node server/relay.js > renders/logs/net_relay.log 2>&1 & R=$!; sleep 1
run() { timeout 85 "$GD" --path . --rendering-method gl_compatibility --resolution 960x540 -- --autotest=net --clean --server=$S "${@:2}" 2>&1 | grep -E "  ok|FAIL|SUMS|STAT|RESULT|SCRIPT ERROR|   at: .*res:|^ERROR" > renders/logs/net_$1.log; }
run 1 --role=1 --uid=u1 --name=Макс & A=$!; run 2 --role=2 --uid=u2 --name=Оля --touch & run 3 --role=3 --uid=u3 --name=Гость & 
wait $A; sleep 6; run back --role=2 --uid=u1 --name=Макс --back &
wait $(jobs -p | grep -v "^$R$"); kill $R; python - <<'P'
import glob,re,collections
t=collections.defaultdict(dict)
for f in glob.glob('renders/logs/net_*.log'):
    for m in re.finditer(r'SUMS (\d+) (\w+)',open(f,encoding='utf8',errors='replace').read()): t[int(m[1])][f[-8:-4]]=m[2]
both=[k for k in t if len(t[k])>1]; bad=[k for k in sorted(both) if len(set(t[k].values()))>1]
print(f'COMPARED {len(both)} moments, last {max(both,default=0)}; different at', {k:t[k] for k in bad} or 'none')
P
for f in renders/logs/net_*.log; do echo "== $f"; grep -v SUMS $f | cut -c1-230; done
