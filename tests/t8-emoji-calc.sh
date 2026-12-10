#!/usr/bin/env bash
# Task 8: emoji mode and ":name" in run mode, the calculator (qalc only alive while the launcher is open,
# Review Focus 4), and shell commands (font, look, coffee, dnd). Media commands are listed but never run:
# they would control the user's real players.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t8-config MONOLINE_STATE_DIR=$PWD/.dev/t8-state MONOLINE_CACHE_DIR=$PWD/.dev/t8-cache
export CLIPHIST_DB_PATH=$PWD/.dev/t8-clip/db
fail() {
  echo "FAIL: $*"; exit 1
}
L() { $D ipc launcher "$@"; }
waitfor() {
  local cond=$1 msg=$2 n=${3:-40}
  for _ in $(seq 1 "$n"); do
    eval "$cond" && return 0
    sleep 0.25
  done
  fail "$msg"
}
errors() { $D log | grep -E 'ReferenceError|TypeError|is not a type|Cannot assign|Unable to assign|is not defined' && fail "QML errors in log" || true; }
paste() { (
  source .dev/nested.env
  WAYLAND_DISPLAY=$WAYLAND_DISPLAY timeout 3 wl-paste --no-newline 2> /dev/null
) || true; }
qalcs() { pgrep -c -P "$(pgrep -g "$(cat .dev/qs.pgid)" -x 'qs|quickshell')" -x qalc || true; }
open_run() {
  L toggle
  waitfor '[[ $(L isOpen) == true ]]' "launcher did not open"
}

rm -rf .dev/t8-config .dev/t8-state .dev/t8-cache .dev/t8-clip
mkdir -p .dev/t8-clip
$D run

# Emoji mode.
L open emoji
waitfor '[[ $(L mode) == emoji ]]' "open emoji gave mode '$(L mode)'"
waitfor '[[ $(L results | wc -l) -gt 100 ]]' "emoji mode lists too few: $(L results | wc -l)"
$D type 'fire'
waitfor '[[ $(L results | head -1) == fire ]]' "emoji search 'fire' → $(L results | head -3 | tr '\n' '|')"
$D shot .dev/t8-emoji.png
$D type -k Return
waitfor '[[ $(L isOpen) == false ]]' "launcher stayed open after picking an emoji"
waitfor '[[ $(paste) == 🔥 ]]' "clipboard holds '$(paste)', want 🔥" 12
# Recently used first next time.
L open emoji
waitfor '[[ $(L results | head -1) == fire ]]' "recent emoji not first: $(L results | head -1)"
L close

# ":name" in run mode.
open_run
$D type ':thumbs'
waitfor '[[ $(L results | head -1) == "thumbs up" ]]' "':thumbs' → $(L results | head -2 | tr '\n' '|')"
$D type -k Escape

# Calculator: qalc starts on demand, answers inline, copies on Enter, and dies with the launcher.
[[ $(qalcs) == 0 ]] || fail "qalc running before any calculation"
open_run
$D type '5 km to miles'
waitfor '[[ $(L results | head -1) == "3.106856 mi" ]]' "calc → $(L results | head -2 | tr '\n' '|')" 60
[[ $(qalcs) -ge 1 ]] || fail "no qalc child while calculating"
[[ $(L selected) == 0 ]] || fail "calc answer not selected"
$D shot .dev/t8-calc.png
$D type -k Return
waitfor '[[ $(paste) == "3.106856 mi" ]]' "clipboard holds '$(paste)'" 12
waitfor '[[ $(qalcs) == 0 ]]' "qalc still running after the launcher closed"
# A bare amount of money lists it in the other usual currencies; a pair with no amount means 1.
open_run
$D type '100 usd'
waitfor '[[ $(L results | head -4 | rg -c "^(€|¥|£|CNY)") == 4 ]]' "100 usd → $(L results | head -4 | tr '\n' '|')" 60
$D shot .dev/t8-currency.png
$D type -k Escape
open_run
$D type 'usd to yen'
waitfor '[[ $(L results | head -1) == ¥* ]]' "usd to yen → $(L results | head -1)" 60
$D type -k Escape
# Non-maths stays out of the calculator.
open_run
$D type 'firefox'
sleep 0.8
[[ $(qalcs) == 0 ]] || fail "'firefox' started qalc"
$D type -k Escape
# Opened and closed quickly while qalc starts (Review Focus 4).
for _ in $(seq 1 10); do
  L toggle
  $D type '2+2'
  L close
done
sleep 1.5
[[ $(qalcs) == 0 ]] || fail "$(qalcs) qalc left after 10 quick toggles"
open_run
$D type 'x'
waitfor '[[ $(L query) == x ]]' "keyboard focus lost after quick toggles (query '$(L query)')"
$D type -k Escape

# Commands.
open_run
# "font …" lists installed families; Enter sets the selected one and keeps the list open.
mono=$(fc-list :spacing=mono family | cut -d, -f1 | grep -v '^Iosevka$' | sort | head -1)
$D type "font $mono"
waitfor '[[ $(L results | head -1) == "$mono" ]]' "'font $mono' → $(L results | head -2 | tr '\n' '|')"
$D type -k Return
waitfor '[[ $($D ipc settings getFont) == "$mono" ]]' "font is $($D ipc settings getFont)"
[[ $(L isOpen) == true ]] || fail "launcher closed after picking a font"
$D type -k Escape
$D ipc settings setFont Iosevka
open_run
$D type 'look palette'
waitfor '[[ $(L results | head -1) == "palette" ]]' "'look palette' → $(L results | head -1)"
$D type -k Return
waitfor '[[ $($D ipc settings getLauncherLook) == palette ]]' "look did not switch"
$D type -k Escape
$D ipc settings setLauncherLook fzf
[[ $($D ipc coffee get) == false ]] || $D ipc coffee toggle
open_run
$D type 'coffee'
waitfor '[[ $(L results | head -1) == "coffee: turn on" ]]' "'coffee' → $(L results | head -1)"
$D type -k Return
waitfor '[[ $($D ipc coffee get) == true ]]' "coffee not on"
$D ipc coffee toggle
open_run
$D type 'dnd'
waitfor '[[ $(L results | head -1) == "notifications: do not disturb on" ]]' "'dnd' → $(L results | head -1)"
$D type -k Return
waitfor '[[ $($D ipc notifications dnd) == true ]]' "dnd not on"
$D ipc notifications toggleDnd
open_run
$D type 'media'
sleep 0.5
L results | grep -q '^media: ' || echo "NOTE: no media commands (no player)"
$D type -k Escape

errors
echo "PASS t8-emoji-calc"
