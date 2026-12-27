#!/bin/bash
# Exports the game: bash tools/build.sh [windows] [web] [android]   (all three without arguments)
cd "$(dirname "$0")/.."; ROOT="$PWD"; GD="${GODOT:-/c/My-progs/Godot/Godot_v4.8-stable_win64.exe}"
[ -x "$GD" ] || GD=godot                                       # on the server
# Always the same key, or phones refuse the update: the debug key of the laptop, on the server it is maxcraft.keystore.
# Set these three to sign with another one.
KEY="$HOME/.android/maxcraft.keystore"; [ -f "$KEY" ] || KEY="$HOME/.android/debug.keystore"
if command -v cygpath >/dev/null; then KEY="$(cygpath -m "$KEY")"; fi
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-$KEY}"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="${GODOT_ANDROID_KEYSTORE_RELEASE_USER:-androiddebugkey}"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:-android}"
mkdir -p build/windows build/web build/android; touch build/.gdignore
one() { case $1 in
  windows) "$GD" --headless --path . --export-release "Windows Desktop" "$ROOT/build/windows/MaxCraft.exe" ;;
  web) "$GD" --headless --path . --export-release "Web" "$ROOT/build/web/index.html"; cp web/cover.jpg build/web/ ;;
  android) "$GD" --headless --path . --export-release "Android" "$ROOT/build/android/MaxCraft.apk" ;; esac; }
"$GD" --headless --path . --import >/dev/null 2>&1
for t in ${@:-windows web android}; do one $t > build/$t.log 2>&1 & done; wait
grep -iE "error|fail" build/*.log | grep -v "Pages in use\|leaked\|Unreferenced" | head; ls -la build/windows build/android build/web | grep -E "MaxCraft|index\.|cover"
