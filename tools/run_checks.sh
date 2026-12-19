#!/usr/bin/env bash
# Reproducible local/CI checks. Usage: bash tools/run_checks.sh /path/to/godot
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${1:-godot}"
mkdir -p "$ROOT/build/logs"
cd "$ROOT"

annotate_errors() {
  local log="$1"
  grep -E 'SCRIPT ERROR|Parse Error|Failed loading script|Failed to load script|^FAIL \[|^ERROR:|SCENE_FAIL|SCENE_SMOKE_RESULT FAIL|LAN_.*_FAIL|LAN_INTEGRATION_RESULT FAIL' "$log" 2>/dev/null | \
    while IFS= read -r line; do printf '::error::%s\n' "$line"; done
}

run_checked() {
  local name="$1"
  shift
  local log="$ROOT/build/logs/$name.log"
  echo "=== $name ==="
  set +e
  "$@" >"$log" 2>&1
  local rc=$?
  set -e
  cat "$log"
  if [ "$rc" -ne 0 ]; then
    annotate_errors "$log"
    echo "::error::$name exited with $rc"
    echo "$name exited with $rc" >&2
    return "$rc"
  fi
  if grep -Eq 'SCRIPT ERROR|Parse Error|Failed loading script|Failed to load script' "$log"; then
    annotate_errors "$log"
    echo "::error::$name contained a GDScript loading/parse error"
    echo "$name contained a GDScript loading/parse error" >&2
    return 1
  fi
}

run_checked import "$GODOT_BIN" --headless --path "$ROOT" --editor --quit --verbose
run_checked unit "$GODOT_BIN" --headless --path "$ROOT" --script res://tests/run_tests.gd
run_checked scene-smoke "$GODOT_BIN" --headless --fixed-fps 60 --path "$ROOT" --script res://tests/scene_smoke.gd
run_checked menu-smoke "$GODOT_BIN" --headless --path "$ROOT" --quit-after 20
run_checked lan-integration bash "$ROOT/tools/run_lan_tests.sh" "$GODOT_BIN"
echo 'ALL_AUTOMATED_CHECKS_PASS'
