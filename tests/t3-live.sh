#!/usr/bin/env bash
# Live segments hide when empty, privacy tracks a real capture stream, and a dev run on the
# real session bus never starts the notification server. (t9 covers the AI segment.)
set -euo pipefail
cd "$(dirname "$0")/.."
source tests/lib.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t3-config MONOLINE_STATE_DIR=$PWD/.dev/t3-state
seg() { $D ipc bar segments | jq -r ".$1"; }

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
wav=$PWD/.dev/t3.wav
pw-record -P '{ application.name = "monoline-test" }' "$wav" &
rec=$!
# Wait for this stream, not just any: another app may already be recording.
for _ in $(seq 1 30); do
  grep -q monoline-test <<< "$($D ipc privacy mic)" && break
  sleep 0.25
done
[[ $(seg privacy) == true ]] || {
  kill $rec
  fail "privacy did not show a recording stream"
}
grep -q monoline-test <<< "$($D ipc privacy mic)" || {
  kill $rec
  fail "mic app list lacks monoline-test"
}
kill $rec
wait $rec 2> /dev/null || true
rm -f "$wav"
for _ in $(seq 1 30); do
  grep -q monoline-test <<< "$($D ipc privacy mic)" || break
  sleep 0.25
done
grep -q monoline-test <<< "$($D ipc privacy mic)" && fail "privacy still lists monoline-test after it stopped"
echo "PASS t3-live"
