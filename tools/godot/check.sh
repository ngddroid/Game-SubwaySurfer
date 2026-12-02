#!/bin/bash
# Parse-checks every GDScript file in game/ (fast; no import needed after the first one).
cd "$(dirname "$0")/../../game"
GODOT="../tools/godot/bin/Godot.app/Contents/MacOS/Godot"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
fail=0
for f in $(find . -name "*.gd" -not -path "./.godot/*" | sed 's|^\./||'); do
  out=$("$GODOT" --headless --path . --check-only --script "res://$f" 2>&1 | grep -E "SCRIPT ERROR|Parse Error|ERROR: Failed" | grep -v -E "Identifier not found: (Bridge|Audio)|Compilation failed|Failed to compile depended scripts" | head -3)
  if [ -n "$out" ]; then echo "== $f"; echo "$out"; fail=1; fi
done
[ $fail -eq 0 ] && echo "all scripts parse"
exit $fail
