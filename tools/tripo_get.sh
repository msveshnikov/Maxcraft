#!/bin/bash
# tripo_get.sh <name> <export task_id> <EpochTime of the link policy> <Signature>
# downloads an exported GLB to blender/tripo/raw/<name>.glb (signed links differ only in these parts)
cd "$(dirname "$0")/.."; R="https://tripo-data.rg1.data.tripo3d.com/creation/algo/mdl/2814749767394221/$2/tripo_convert_$2_meshopt.glb"
P=$(printf '{"Statement":[{"Resource":"%s","Condition":{"DateLessThan":{"AWS:EpochTime":%s}}}]}' "$R" "$3" | base64 -w0 | tr '+=/' '-_~')
curl -sS -f -o "blender/tripo/raw/$1.glb" "$R?Key-Pair-Id=K1676C64NMVM2J&Policy=$P&Signature=$4" && echo "$1 $(head -c 4 "blender/tripo/raw/$1.glb") $(stat -c %s "blender/tripo/raw/$1.glb")"
