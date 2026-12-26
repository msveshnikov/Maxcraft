#!/bin/bash
# All procedural models, three Blenders at a time: tools/models.sh [name ...]
cd "$(dirname "$0")/.."; BL=$(ls -d "/c/Program Files/Blender Foundation/"*/blender.exe | tail -1)
N=${@:-$(grep -A1 '^@model' blender/scripts/make_models.py | sed -n 's/^def \([a-z_0-9]*\).*/\1/p')}
echo $N | xargs -n 5 -P 3 sh -c '"$0" -b --factory-startup -P blender/scripts/make_models.py -- "$@" 2>&1 | grep -E "MODEL|Error|line [0-9]"' "$BL"
