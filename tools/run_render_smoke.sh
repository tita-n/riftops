#!/usr/bin/env bash
# Real Compatibility-renderer evidence using Xvfb and Mesa software OpenGL.
# Usage: bash tools/run_render_smoke.sh /path/to/godot [all|game|asset]
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${1:-godot}"
MODE="${2:-all}"
LOG="$ROOT/build/logs/render-smoke.log"
ASSET_LOG="$ROOT/build/logs/asset-render-smoke.log"
mkdir -p "$ROOT/build/logs"
cd "$ROOT"

if ! command -v xvfb-run >/dev/null 2>&1; then
  echo '::error::xvfb-run is required for render smoke (Debian/Ubuntu: sudo apt install xvfb xauth)' >&2
  exit 127
fi
if [[ "$MODE" != "all" && "$MODE" != "game" && "$MODE" != "asset" ]]; then
  echo "Unknown render mode: $MODE" >&2
  exit 2
fi

run_render() {
  local script="$1"
  local log="$2"
  set +e
  timeout 90s xvfb-run -a -s '-screen 0 1280x720x24' \
    env LIBGL_ALWAYS_SOFTWARE=1 \
    "$GODOT_BIN" --path "$ROOT" --audio-driver Dummy --rendering-driver opengl3 \
    --resolution 960x540 --script "res://tests/$script" >"$log" 2>&1
  local rc=$?
  set -e
  cat "$log"
  if [ "$rc" -ne 0 ]; then
    grep -E 'SCRIPT ERROR|Parse Error|^ERROR:|RENDER_FAIL|ASSET_RENDER_FAIL|WATCHDOG' "$log" 2>/dev/null | \
      while IFS= read -r line; do printf '::error::%s\n' "$line"; done
    echo "::error::$script exited with $rc" >&2
    return "$rc"
  fi
  if grep -Eq 'SCRIPT ERROR|Parse Error|^ERROR:|RENDER_FAIL|ASSET_RENDER_FAIL' "$log"; then
    grep -E 'SCRIPT ERROR|Parse Error|^ERROR:|RENDER_FAIL|ASSET_RENDER_FAIL' "$log" | \
      while IFS= read -r line; do printf '::error::%s\n' "$line"; done
    echo "::error::$script log contains an execution error" >&2
    return 1
  fi
}

evidence_logs=()
if [[ "$MODE" == "all" || "$MODE" == "game" ]]; then
  run_render render_smoke.gd "$LOG"
  test -s build/logs/menu-render.png
  test -s build/logs/solo-combat-render.png
  grep -q 'RENDER_SMOKE_RESULT PASS' "$LOG"
  evidence_logs+=("$LOG")
  echo 'RENDER_SMOKE_SHELL_RESULT PASS'
fi
if [[ "$MODE" == "all" || "$MODE" == "asset" ]]; then
  run_render asset_render_smoke.gd "$ASSET_LOG"
  test -s build/logs/asset-pipeline-render.png
  test -s build/logs/kestrel-locomotion-render.png
  grep -q 'ASSET_RENDER_RESULT PASS' "$ASSET_LOG"
  evidence_logs+=("$ASSET_LOG")
  echo 'ASSET_RENDER_SHELL_RESULT PASS'
fi
if [ "${GITHUB_ACTIONS:-false}" = 'true' ]; then
  # Preview chunks are emitted directly by GDScript. Keep shell notices compact
  # so each split step remains below GitHub's ten-annotation limit.
  grep -hE '^(RENDER_SMOKE_RESULT PASS|ASSET_RENDER_RESULT PASS)' "${evidence_logs[@]}" | \
    while IFS= read -r line; do printf '::notice::%s\n' "$line"; done
fi
