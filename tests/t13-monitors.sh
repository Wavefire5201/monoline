#!/usr/bin/env bash
# With two monitors each bar lists its own monitor's workspaces and shows the title only for a
# window on its monitor.
set -euo pipefail
cd "$(dirname "$0")/.."
source tests/lib.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t13-config MONOLINE_STATE_DIR=$PWD/.dev/t13-state

$D run
eval "$($D env | grep -E '^(WAYLAND_DISPLAY|HYPRLAND_INSTANCE_SIGNATURE)=' | sed 's/^/export /')"
H() { hyprctl dispatch "$1" > /dev/null; }
win=""
cleanup() {
  [[ -n $win ]] && kill "$win" 2> /dev/null
  hyprctl output remove ML-TEST2 > /dev/null 2>&1 || true
}
trap cleanup EXIT
H 'hl.dsp.focus({ workspace = 1 })'

hyprctl output create headless ML-TEST2 > /dev/null
waitfor '[[ $($D ipc bar perMonitor | jq length) == 2 ]]' "no second bar: $($D ipc bar perMonitor)"
H 'hl.dsp.focus({ monitor = "ML-TEST2" })'
H 'hl.dsp.focus({ workspace = 7 })'
bar() { $D ipc bar perMonitor | jq -c --arg s "$1" ".[] | select(.screen == \$s) | $2"; }
waitfor '[[ $(bar ML-TEST2 .active) == 7 ]]' "ML-TEST2 bar: $(bar ML-TEST2 .)"
[[ $(bar ML-TEST2 '.ids | index(7) != null') == true ]] || fail "ML-TEST2 lacks 7: $(bar ML-TEST2 .)"
[[ $(bar ML-TEST '.ids | index(7) == null') == true ]] || fail "ML-TEST lists ML-TEST2's workspace 7: $(bar ML-TEST .)"
[[ $(bar ML-TEST .active) == 1 ]] || fail "ML-TEST active should stay 1: $(bar ML-TEST .)"

# A window on ML-TEST2: its title shows on that bar only.
setsid kitty --class t13win -T "t13 window" sleep 60 > /dev/null 2>&1 &
win=$!
waitfor '[[ $(bar ML-TEST2 .title) == "\"t13 window\"" ]]' "ML-TEST2 title: $(bar ML-TEST2 .title)"
[[ $(bar ML-TEST .title) == '""' ]] || fail "ML-TEST shows the other monitor's title: $(bar ML-TEST .title)"
cleanup
win=""
waitfor '[[ $($D ipc bar perMonitor | jq length) == 1 ]]' "second bar left behind"
H 'hl.dsp.focus({ monitor = "ML-TEST" })'

# A shell started over an already focused window shows its title straight away.
setsid kitty --class t13win -T "t13 first" sleep 60 > /dev/null 2>&1 &
win=$!
waitfor '[[ $($D ipc bar titleText) == "t13 first" ]]' "title before restart: '$($D ipc bar titleText)'"
$D run
waitfor '[[ $($D ipc bar titleText) == "t13 first" ]]' "title after restart: '$($D ipc bar titleText)'"
# …and none on an empty workspace.
H 'hl.dsp.focus({ workspace = 4 })'
waitfor '[[ $($D ipc bar titleText) == "" ]]' "empty workspace shows '$($D ipc bar titleText)'"
H 'hl.dsp.focus({ workspace = 1 })'
echo "PASS t13"
