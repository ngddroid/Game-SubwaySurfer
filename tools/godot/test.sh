#!/bin/bash
# Headless difficulty validator: patterns, decision horizon, perfect bot, human-like bot, determinism.
#   tools/godot/test.sh [seeds] [metres]
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-tools/godot/bin/Godot.app/Contents/MacOS/Godot}"
"$GODOT" --headless --path game --import >/dev/null 2>&1 || true
"$GODOT" --headless --path game --script res://tests/validate.gd -- "${1:-60}" "${2:-7000}"
