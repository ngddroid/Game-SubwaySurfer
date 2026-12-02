#!/bin/bash
# Bakes the world kits (game/baked/kit_*.res). Args: optional world ids (harbor monsoon neon frost coral ember).
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-tools/godot/bin/Godot.app/Contents/MacOS/Godot}"
"$GODOT" --headless --path game --import >/dev/null 2>&1 || true
"$GODOT" --headless --path game --script res://tests/bake.gd -- "$@" 2>&1 | grep -E "baked|ERROR|error" | head -20
ls -la game/baked
