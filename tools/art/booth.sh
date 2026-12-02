#!/bin/bash
# Renders UI art from the real 3D game (portraits, icon, district postcards) into art/out, then packs it.
# Needs a display (the window stays on top for ~1 minute).
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-tools/godot/bin/Godot.app/Contents/MacOS/Godot}"
OUT="$(pwd)/art/out"
mkdir -p "$OUT"
RUN=("$GODOT" --path game --rendering-method mobile --resolution 720x1600 --always-on-top --position 0,0 --disable-vsync --)
timeout 120 "${RUN[@]}" booth="$OUT" 2>&1 | grep -E "booth" || true
for w in 0 1 2 3 4 5; do
  timeout 60 "${RUN[@]}" booth="$OUT" district=$w 2>&1 | grep -E "booth: district" || true
done
python3 tools/art/pack.py
