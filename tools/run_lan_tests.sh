#!/usr/bin/env bash
# Real two-process ENet integration tests over loopback. No mocked RPC transport.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${1:-godot}"
PORT="${RIFT_TEST_PORT:-46757}"
export RIFT_TEST_PORT="$PORT"
mkdir -p "$ROOT/build/logs"
cd "$ROOT"

run_pair() {
  local host_script="$1" client_script="$2" host_log="$3" client_log="$4" host_pass="$5" client_pass="$6"
  "$GODOT_BIN" --headless --path "$ROOT" --script "res://tests/$host_script" >"$host_log" 2>&1 &
  local host_pid=$!
  sleep 1
  "$GODOT_BIN" --headless --path "$ROOT" --script "res://tests/$client_script" >"$client_log" 2>&1
  local client_rc=$?
  if [ "$client_rc" -ne 0 ]; then
    kill "$host_pid" 2>/dev/null || true
  fi
  wait "$host_pid"
  local host_rc=$?
  if [ "$host_rc" -ne 0 ] || [ "$client_rc" -ne 0 ] || \
     ! grep -q "$host_pass" "$host_log" || ! grep -q "$client_pass" "$client_log"; then
    printf '::error::LAN_PAIR_DIAGNOSTIC host_rc=%d client_rc=%d host_log=%s client_log=%s\n' \
      "$host_rc" "$client_rc" "$host_log" "$client_log"
    grep -E 'LAN_|SCRIPT ERROR|ERROR:' "$host_log" 2>/dev/null | tail -35 | \
      while IFS= read -r line; do printf '::error::LAN_HOST_TAIL %s\n' "$line"; done
    grep -E 'LAN_|SCRIPT ERROR|ERROR:' "$client_log" 2>/dev/null | tail -35 | \
      while IFS= read -r line; do printf '::error::LAN_CLIENT_TAIL %s\n' "$line"; done
    printf '\n--- %s ---\n' "$host_log"
    cat "$host_log"
    printf '\n--- %s ---\n' "$client_log"
    cat "$client_log"
    return 1
  fi
  return 0
}

if ! run_pair lan_movement_host.gd lan_movement_client.gd \
  build/logs/lan-movement-host.log build/logs/lan-movement-client.log LAN_MOVEMENT_HOST_PASS LAN_MOVEMENT_CLIENT_PASS; then
  echo 'LAN_MOVEMENT_INTEGRATION_RESULT FAIL'
  exit 1
fi
echo 'LAN_MOVEMENT_INTEGRATION_RESULT PASS'
sleep 0.2

if ! run_pair lan_loadout_host.gd lan_loadout_client.gd \
  build/logs/lan-loadout-host.log build/logs/lan-loadout-client.log LAN_LOADOUT_HOST_PASS LAN_LOADOUT_CLIENT_PASS; then
  echo 'LAN_LOADOUT_INTEGRATION_RESULT FAIL'
  exit 1
fi
echo 'LAN_LOADOUT_INTEGRATION_RESULT PASS'
sleep 0.2

if ! run_pair lan_host_test.gd lan_client_test.gd \
  build/logs/lan-host.log build/logs/lan-client.log LAN_HOST_TEST_PASS LAN_CLIENT_TEST_PASS; then
  echo 'LAN_INTEGRATION_RESULT FAIL combat pair'
  exit 1
fi

if grep -q 'LAN_MOVEMENT_HOST_PASS' build/logs/lan-movement-host.log && \
   grep -q 'LAN_MOVEMENT_CLIENT_PASS' build/logs/lan-movement-client.log && \
   grep -q 'LAN_LOADOUT_HOST_PASS' build/logs/lan-loadout-host.log && \
   grep -q 'LAN_LOADOUT_CLIENT_PASS' build/logs/lan-loadout-client.log && \
   grep -q 'LAN_HOST_TEST_PASS' build/logs/lan-host.log && \
   grep -q 'LAN_CLIENT_TEST_PASS' build/logs/lan-client.log; then
  echo 'LAN_INTEGRATION_RESULT PASS'
  exit 0
fi
echo 'LAN_INTEGRATION_RESULT FAIL missing pass evidence'
exit 1
