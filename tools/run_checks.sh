#!/usr/bin/env bash
# Reproducible local/CI checks. Usage: bash tools/run_checks.sh /path/to/godot
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${1:-godot}"
mkdir -p "$ROOT/build/logs"
cd "$ROOT"

annotate_errors() {
  local log="$1"
  grep -E 'SCRIPT ERROR|Parse Error|Failed loading script|Failed to load script|^FAIL \[|^ERROR:|ASSET_SMOKE_FAIL|ASSET_SMOKE_RESULT FAIL|SCENE_FAIL|SCENE_SMOKE_RESULT FAIL|CHECKPOINT_A_SCENE_FAIL|CHECKPOINT_A_SCENE_RESULT FAIL|MOTOR_FAIL|MOTOR_SMOKE_RESULT FAIL|LAN_.*_FAIL|LAN_.*RESULT FAIL|WATCHDOG' "$log" 2>/dev/null | \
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
    printf '::error::STEP_DIAGNOSTIC name=%s rc=%d log=%s\n' "$name" "$rc" "$log"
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

run_checked asset-pipeline-unit python3 -m unittest discover -s "$ROOT/tools/asset_validation" -p 'test_*.py' -v
run_checked asset-validation python3 "$ROOT/tools/asset_validation/validate_assets.py"
run_checked import timeout 60s "$GODOT_BIN" --headless --path "$ROOT" --editor --quit --verbose
run_checked asset-smoke timeout 60s "$GODOT_BIN" --headless --path "$ROOT" --script res://tests/asset_smoke.gd
run_checked unit timeout 90s "$GODOT_BIN" --headless --path "$ROOT" --script res://tests/run_tests.gd
run_checked scene-smoke timeout 70s "$GODOT_BIN" --headless --fixed-fps 60 --path "$ROOT" --script res://tests/scene_smoke.gd
run_checked checkpoint-a-scene timeout 70s "$GODOT_BIN" --headless --fixed-fps 60 --path "$ROOT" --script res://tests/checkpoint_a_scene.gd
run_checked motor-smoke timeout 70s "$GODOT_BIN" --headless --fixed-fps 60 --path "$ROOT" --script res://tests/motor_smoke.gd
run_checked menu-smoke timeout 30s "$GODOT_BIN" --headless --path "$ROOT" --quit-after 20
run_checked lan-integration timeout 90s bash "$ROOT/tools/run_lan_tests.sh" "$GODOT_BIN"
echo 'ALL_AUTOMATED_CHECKS_PASS'
annotate_lan_evidence() {
  local label="$1"
  shift
  local evidence=""
  while IFS= read -r line; do
    if [ -n "$evidence" ]; then
      evidence+=" | "
    fi
    evidence+="$line"
  done < <(grep -hE '^LAN_.*_PASS' "$@" 2>/dev/null || true)
  if [ -n "$evidence" ]; then
    printf '::notice::%s %s\n' "$label" "$evidence"
  fi
}
if [ "${GITHUB_ACTIONS:-false}" = 'true' ]; then
  grep -hE '^(ASSET_VALIDATION_RESULT|ASSET_SMOKE_ATTACHMENTS|ASSET_SMOKE_RESULT PASS|UNIT_RESULT|SCENE_SMOKE_EVIDENCE|CHECKPOINT_A_SCENE_EVIDENCE|CHECKPOINT_A_SCENE_RESULT|MOTOR_SMOKE_EVIDENCE)' \
    build/logs/asset-validation.log build/logs/asset-smoke.log build/logs/unit.log build/logs/scene-smoke.log build/logs/checkpoint-a-scene.log build/logs/motor-smoke.log | \
    while IFS= read -r line; do printf '::notice::%s\n' "$line"; done
  # GitHub limits each step to ten annotations. Keep all six required LAN pass
  # markers visible in two notices instead of letting later pairs be truncated.
  annotate_lan_evidence LAN_MOVEMENT_EVIDENCE \
    build/logs/lan-movement-host.log build/logs/lan-movement-client.log
  annotate_lan_evidence LAN_LOADOUT_COMBAT_EVIDENCE \
    build/logs/lan-loadout-host.log build/logs/lan-loadout-client.log \
    build/logs/lan-host.log build/logs/lan-client.log
fi
