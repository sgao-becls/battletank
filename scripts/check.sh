#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
GODOT=${GODOT:-godot}
"$GODOT" --headless --path "$ROOT" --import
CODE=0
OUT=$("$GODOT" --headless --fixed-fps 60 --quit-after 200000 --path "$ROOT" res://tests/run_tests.tscn 2>&1) || CODE=$?
printf '%s\n' "$OUT"
[[ $CODE -eq 0 ]] || exit 1
if grep -Eq 'SCRIPT ERROR|Parse Error|Failed to load|^ERROR:' <<<"$OUT"; then exit 1; fi
grep -Fxq 'ALL TESTS PASSED' <<<"$OUT"
