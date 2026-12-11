#!/usr/bin/env bash
# A window that asks for attention (xdg-activation, as a browser opening a tab) on another workspace:
# its number flashes orange, then stays orange; going there clears it.
set -euo pipefail
cd "$(dirname "$0")/.."
source tests/lib.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t23-config MONOLINE_STATE_DIR=$PWD/.dev/t23-state
rm -rf "$MONOLINE_CONFIG_DIR"

$D run
sleep 1
$D ipc wm focus 1
orange() { # pixels of the urgent colour on the workspaces segment
  $D shot .dev/t23.png > /dev/null 2>&1
  magick .dev/t23.png -crop 400x30+0+1409 +repage -fill black +opaque '#e69875' -fill white -opaque '#e69875' -format '%[fx:int(mean*w*h)]' info:
}
[[ $(orange) == 0 ]] || fail "orange on the bar before anything asked for attention"

nested hyprctl dispatch "hl.dsp.exec_cmd(\"python3 $PWD/tests/fixtures/urgent-window.py t23urgent 1\", { workspace = \"4 silent\" })" > /dev/null
waitfor '[[ $($D ipc debug urgent) == 4 ]]' "workspace 4 not urgent: [$($D ipc debug urgent)]"
sleep 3.5 # past the flashing: lit for good
(($(orange) > 200)) || fail "urgent workspace 4 not lit: $(orange) orange pixels"

$D ipc wm focus 4
waitfor '[[ -z $($D ipc debug urgent) ]]' "urgent after going to 4: [$($D ipc debug urgent)]"
sleep 0.5
[[ $(orange) == 0 ]] || fail "orange stayed after the window was seen"
pid=$(nested hyprctl clients -j | jq -r '.[] | select(.class == "t23urgent") | .pid')
[[ -n $pid ]] && kill "$pid"
errors
echo "PASS t23"
