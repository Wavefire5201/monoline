#!/usr/bin/env bash
# Brightness: a backlight through brightnessctl, else a monitor over DDC/CI through ddcutil (both
# faked, so the real screen is never touched). Steps and sets show the OSD; DDC writes coalesce; the
# bar segment and the menu level follow the level. With neither, nothing shows.
set -euo pipefail
cd "$(dirname "$0")/.."
source tests/lib.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t12-config MONOLINE_STATE_DIR=$PWD/.dev/t12-state
export FAKE_BACKLIGHT=$PWD/.dev/t12-backlight FAKE_DDC=$PWD/.dev/t12-ddc PATH=$PWD/tests/fixtures/backlight-bin:$PATH
B() { $D ipc brightness "$@"; }
rm -rf "$MONOLINE_CONFIG_DIR" "$FAKE_DDC" "$FAKE_DDC.log"

echo 50 > "$FAKE_BACKLIGHT"
$D run
waitfor '[[ $(B available) == true ]]' "backlight not found"
[[ $(B backend) == backlight ]] || fail "backend '$(B backend)', want backlight"
B step 5
waitfor '[[ $($D ipc osd visible) == true ]]' "OSD not shown after a brightness step"
[[ $($D ipc osd text) == "bri "*" 55%" ]] || fail "OSD text '$($D ipc osd text)', want 'bri … 55%'"
waitfor '[[ $(cat "$FAKE_BACKLIGHT") == 55 ]]' "backlight is $(cat "$FAKE_BACKLIGHT"), want 55"
B step -10
waitfor '[[ $($D ipc osd text) == *" 45%" ]]' "OSD text '$($D ipc osd text)' after step -10, want 45%"
B set 0
waitfor '[[ $(cat "$FAKE_BACKLIGHT") == 1 ]]' "set 0 left the backlight at $(cat "$FAKE_BACKLIGHT"), want 1 (never black)"
[[ $($D ipc debug segment brightness) == true ]] || fail "no brightness segment with a backlight"

# A DDC monitor: steps build on each other while a write is out, and only the newest goes out.
rm -f "$FAKE_BACKLIGHT"
echo 40 > "$FAKE_DDC"
$D run
waitfor '[[ $(B backend) == ddc ]]' "DDC monitor not found (backend '$(B backend)')"
[[ $(B get) == 40 ]] || fail "level $(B get), want 40"
for _ in 1 2 3 4 5 6; do B step 5; done
[[ $(B get) == 70 ]] || fail "level $(B get) after six steps, want 70 at once"
waitfor '[[ $(cat "$FAKE_DDC") == 70 ]]' "monitor at $(cat "$FAKE_DDC"), want 70"
writes=$(wc -l < "$FAKE_DDC.log")
((writes < 6)) || fail "$writes DDC writes for six quick steps, want them coalesced"
B set 0
waitfor '[[ $(cat "$FAKE_DDC") == 0 ]]' "monitor at $(cat "$FAKE_DDC") after set 0, want 0"
# Changed on the monitor itself: refresh reads it.
echo 33 > "$FAKE_DDC"
B refresh
waitfor '[[ $(B get) == 33 ]]' "refresh read $(B get), want 33"

# The menu level: its value on the top level, choices with the current one selected.
B set 50
waitfor '[[ $(cat "$FAKE_DDC") == 50 ]]' "monitor at $(cat "$FAKE_DDC"), want 50"
L menu ""
waitfor '[[ $(L isOpen) == true ]] && grep -qx brightness <<< "$(L results)"' "no brightness on the top level: $(L results | tr '\n' '|')"
L menu brightness
waitfor '[[ $($D ipc debug menuPath) == brightness ]]' "menu brightness did not open"
sel=$(L results | sed -n "$(($(L selected) + 1))p")
[[ $sel == "50%" ]] || fail "brightness menu opened on '$sel', want 50%"
$D type -k Up
$D type -k Up
$D type -k Up
$D type -k Up
$D type -k Return # four Ups from 50%: 75%, 100%, dimmer, brighter
waitfor '[[ $(cat "$FAKE_DDC") == 60 ]]' "brighter left the monitor at $(cat "$FAKE_DDC"), want 60"
[[ $(L isOpen) == true ]] || fail "the menu closed after brighter"
L close
errors

# Neither: no segment, no OSD.
rm -f "$FAKE_DDC"
$D run
sleep 1
[[ $(B available) == false ]] || fail "brightness reported without a backlight or monitor"
[[ $($D ipc debug segment brightness) == false ]] || fail "brightness segment shown without a display to drive"
B step 5
sleep 0.5
[[ $($D ipc osd visible) == false ]] || fail "OSD shown without a backlight"
echo "PASS t12"
