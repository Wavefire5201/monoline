#!/usr/bin/env bash
# `brightness step` changes the backlight through brightnessctl and shows the level in the OSD;
# without a backlight it does nothing.
set -euo pipefail
cd "$(dirname "$0")/.."
source tests/lib.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t12-config MONOLINE_STATE_DIR=$PWD/.dev/t12-state
export FAKE_BACKLIGHT=$PWD/.dev/t12-backlight PATH=$PWD/tests/fixtures/backlight-bin:$PATH

echo 50 > "$FAKE_BACKLIGHT"
$D run
waitfor '[[ $($D ipc brightness available) == true ]]' "backlight not found"
$D ipc brightness step 5
waitfor '[[ $($D ipc osd visible) == true ]]' "OSD not shown after a brightness step"
[[ $($D ipc osd text) == "bri "*" 55%" ]] || fail "OSD text '$($D ipc osd text)', want 'bri … 55%'"
[[ $(cat "$FAKE_BACKLIGHT") == 55 ]] || fail "backlight is $(cat "$FAKE_BACKLIGHT"), want 55"
$D ipc brightness step -10
waitfor '[[ $($D ipc osd text) == *" 45%" ]]' "OSD text '$($D ipc osd text)' after step -10, want 45%"

# No backlight: no OSD.
rm -f "$FAKE_BACKLIGHT"
$D run
sleep 1
[[ $($D ipc brightness available) == false ]] || fail "backlight reported without one"
$D ipc brightness step 5
sleep 0.5
[[ $($D ipc osd visible) == false ]] || fail "OSD shown without a backlight"
echo "PASS t12"
