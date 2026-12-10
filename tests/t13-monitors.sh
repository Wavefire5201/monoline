#!/usr/bin/env bash
# Task 13: with two monitors each bar lists its own monitor's workspaces and shows the title only for a
# window on its monitor.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t13-config MONOLINE_STATE_DIR=$PWD/.dev/t13-state
fail() {
  echo "FAIL: $* (lines ${BASH_LINENO[*]})"; exit 1
}
waitfor() {
  local cond=$1 msg=$2
  for _ in $(seq 1 40); do
    eval "$cond" && return 0
    sleep 0.25
  done
  fail "$msg"
}

$D run
eval "$($D env | grep -E '^(WAYLAND_DISPLAY|HYPRLAND_INSTANCE_SIGNATURE)=' | sed 's/^/export /')"
H() { hyprctl dispatch "$1" > /dev/null; }
win=""
cleanup() {
  [[ -n $win ]] && kill "$win" 2> /dev/null
  hyprctl output remove HL-TEST2 > /dev/null 2>&1 || true
}
trap cleanup EXIT
H 'hl.dsp.focus({ workspace = 1 })'

hyprctl output create headless HL-TEST2 > /dev/null
waitfor '[[ $($D ipc bar perMonitor | jq length) == 2 ]]' "no second bar: $($D ipc bar perMonitor)"
H 'hl.dsp.focus({ monitor = "HL-TEST2" })'
H 'hl.dsp.focus({ workspace = 7 })'
bar() { $D ipc bar perMonitor | jq -c --arg s "$1" ".[] | select(.screen == \$s) | $2"; }
waitfor '[[ $(bar HL-TEST2 .active) == 7 ]]' "HL-TEST2 bar: $(bar HL-TEST2 .)"
[[ $(bar HL-TEST2 '.ids | index(7) != null') == true ]] || fail "HL-TEST2 lacks 7: $(bar HL-TEST2 .)"
[[ $(bar HL-TEST '.ids | index(7) == null') == true ]] || fail "HL-TEST lists HL-TEST2's workspace 7: $(bar HL-TEST .)"
[[ $(bar HL-TEST .active) == 1 ]] || fail "HL-TEST active should stay 1: $(bar HL-TEST .)"

# A window on HL-TEST2: its title shows on that bar only.
setsid kitty --class t13win -T "t13 window" sleep 60 > /dev/null 2>&1 &
win=$!
waitfor '[[ $(bar HL-TEST2 .title) == "\"t13 window\"" ]]' "HL-TEST2 title: $(bar HL-TEST2 .title)"
[[ $(bar HL-TEST .title) == '""' ]] || fail "HL-TEST shows the other monitor's title: $(bar HL-TEST .title)"
cleanup
win=""
waitfor '[[ $($D ipc bar perMonitor | jq length) == 1 ]]' "second bar left behind"
H 'hl.dsp.focus({ monitor = "HL-TEST" })'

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
