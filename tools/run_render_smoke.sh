#!/usr/bin/env bash
# Real Compatibility-renderer evidence using Xvfb and Mesa software OpenGL.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${1:-godot}"
LOG="$ROOT/build/logs/render-smoke.log"
mkdir -p "$ROOT/build/logs"
cd "$ROOT"

if ! command -v xvfb-run >/dev/null 2>&1; then
  echo '::error::xvfb-run is required for render smoke (Debian/Ubuntu: sudo apt install xvfb xauth)' >&2
  exit 127
fi

set +e
timeout 90s xvfb-run -a -s '-screen 0 1280x720x24' \
  env LIBGL_ALWAYS_SOFTWARE=1 \
  "$GODOT_BIN" --path "$ROOT" --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 960x540 --script res://tests/render_smoke.gd >"$LOG" 2>&1
RC=$?
set -e
cat "$LOG"

if [ "$RC" -ne 0 ]; then
  grep -E 'SCRIPT ERROR|Parse Error|^ERROR:|RENDER_FAIL|WATCHDOG' "$LOG" 2>/dev/null | \
    while IFS= read -r line; do printf '::error::%s\n' "$line"; done
  echo "::error::render-smoke exited with $RC" >&2
  exit "$RC"
fi
if grep -Eq 'SCRIPT ERROR|Parse Error|^ERROR:|RENDER_FAIL' "$LOG"; then
  grep -E 'SCRIPT ERROR|Parse Error|^ERROR:|RENDER_FAIL' "$LOG" | \
    while IFS= read -r line; do printf '::error::%s\n' "$line"; done
  echo '::error::render-smoke log contains an execution error' >&2
  exit 1
fi
test -s build/logs/menu-render.png
test -s build/logs/solo-combat-render.png
grep -q 'RENDER_SMOKE_RESULT PASS' "$LOG"
if [ "${GITHUB_ACTIONS:-false}" = 'true' ]; then
  grep -E '^(RENDER_EVIDENCE|RENDER_SMOKE_RESULT PASS)' "$LOG" | \
    while IFS= read -r line; do printf '::notice::%s\n' "$line"; done
fi
echo 'RENDER_SMOKE_SHELL_RESULT PASS'
