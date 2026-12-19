#!/usr/bin/env bash
# Real two-process ENet integration test over loopback. No mocked RPC transport.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${1:-godot}"
PORT="${RIFT_TEST_PORT:-46757}"
export RIFT_TEST_PORT="$PORT"
mkdir -p "$ROOT/build/logs"
cd "$ROOT"

"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/lan_host_test.gd > build/logs/lan-host.log 2>&1 &
HOST_PID=$!
sleep 1
"$GODOT_BIN" --headless --path "$ROOT" --script res://tests/lan_client_test.gd > build/logs/lan-client.log 2>&1
CLIENT_RC=$?
if [ "$CLIENT_RC" -ne 0 ]; then
  kill "$HOST_PID" 2>/dev/null || true
fi
wait "$HOST_PID"
HOST_RC=$?

printf '\n--- LAN host log ---\n'
cat build/logs/lan-host.log
printf '\n--- LAN client log ---\n'
cat build/logs/lan-client.log

if [ "$HOST_RC" -eq 0 ] && [ "$CLIENT_RC" -eq 0 ] && \
   grep -q 'LAN_HOST_TEST_PASS' build/logs/lan-host.log && \
   grep -q 'LAN_CLIENT_TEST_PASS' build/logs/lan-client.log; then
  echo 'LAN_INTEGRATION_RESULT PASS'
  exit 0
fi
echo "LAN_INTEGRATION_RESULT FAIL host_rc=$HOST_RC client_rc=$CLIENT_RC"
exit 1
