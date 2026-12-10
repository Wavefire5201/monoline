#!/usr/bin/env bash
# Task 3: live segments hide when empty, privacy tracks a real capture stream, AI usage shows up,
# and a dev run on the real session bus never starts the notification server.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t3-config MONOLINE_STATE_DIR=$PWD/.dev/t3-state
fail() {
  echo "FAIL: $*"; exit 1
}
seg() { $D ipc bar segments | jq -r ".$1"; }
errors() { $D log | grep -E 'ReferenceError|TypeError|is not a type|Cannot assign|Unable to assign' && fail "QML errors in log" || true; }

# Private bus: no Mpris players, no tray items; the notification server runs.
$D run --dbus
sleep 2
errors
[[ $(seg media) == false ]] || fail "media visible with no player"
[[ $(seg tray) == false ]] || fail "tray visible with no items"
[[ $(seg notif) == true ]] || fail "notif segment hidden although the server runs"
# A player that has played shows up and stays (dimmed) once paused; one that never played doesn't.
$D dbus python3 tests/fixtures/fake-mpris.py Paused > /dev/null 2>&1 &
fp=$!
sleep 1.2
[[ $(seg media) == false ]] || {
  kill $fp
  fail "media shown for a player that never played"
}
kill $fp
wait $fp 2> /dev/null || true
$D dbus python3 tests/fixtures/fake-mpris.py PlayThenPause > /dev/null 2>&1 &
fp=$!
for _ in $(seq 1 20); do
  [[ $(seg media) == true ]] && break
  sleep 0.1
done
[[ $(seg media) == true ]] || {
  kill $fp
  fail "media hidden while a player plays"
}
sleep 1.5
[[ $(seg media) == true ]] || {
  kill $fp
  fail "media hidden after pausing"
}
kill $fp
wait $fp 2> /dev/null || true

# Real bus: notification server must stay off; privacy follows a capture stream.
$D run
sleep 2
errors
[[ $(seg notif) == false ]] || fail "notif server started on the real session bus"
# The collector reads browser cookies through the keyring, so it needs the real bus.
for _ in $(seq 1 60); do
  [[ $(seg ai) == true ]] && break
  sleep 0.5
done
[[ $(seg ai) == true ]] || fail "ai usage never appeared"
wav=$PWD/.dev/t3.wav
pw-record -P '{ application.name = "monoline-test" }' "$wav" &
rec=$!
# Wait for this stream, not just any: another app may already be recording.
for _ in $(seq 1 30); do
  $D ipc privacy mic | grep -q monoline-test && break
  sleep 0.25
done
[[ $(seg privacy) == true ]] || {
  kill $rec
  fail "privacy did not show a recording stream"
}
$D ipc privacy mic | grep -q monoline-test || {
  kill $rec
  fail "mic app list lacks monoline-test"
}
kill $rec
wait $rec 2> /dev/null || true
rm -f "$wav"
for _ in $(seq 1 30); do
  $D ipc privacy mic | grep -q monoline-test || break
  sleep 0.25
done
$D ipc privacy mic | grep -q monoline-test && fail "privacy still lists monoline-test after it stopped"
echo "PASS t3-live"
