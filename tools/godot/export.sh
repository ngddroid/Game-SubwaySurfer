#!/bin/bash
# Exports the Godot project (game/) to app/src/main/assets/godot/courier.pck.
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-tools/godot/bin/Godot.app/Contents/MacOS/Godot}"
mkdir -p app/src/main/assets/godot
"$GODOT" --headless --path game --import >/dev/null 2>&1 || true
"$GODOT" --headless --path game --export-pack "Android" ../app/src/main/assets/godot/courier.pck 2>&1 | grep -v "^$" | tail -5
ls -la app/src/main/assets/godot/courier.pck
