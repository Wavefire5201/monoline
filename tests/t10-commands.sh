#!/usr/bin/env bash
# Launcher commands and submenus: search IPC, settings, font and look lists, power, screenshots.
set -euo pipefail
cd "$(dirname "$0")/.."
source tests/lib.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t10-config MONOLINE_STATE_DIR=$PWD/.dev/t10-state

rm -rf "$MONOLINE_CONFIG_DIR" "$MONOLINE_STATE_DIR"
$D run
sleep 1

# search: works on the very first open, before the launcher has been built.
L search power
waitfor '[[ $(L isOpen) == true && $(L query) == power ]]' "search power: open=$(L isOpen) query='$(L query)'"
L close
L search bluetooth
waitfor '[[ $(L query) == bluetooth ]]' "second search: query='$(L query)'"
L close

has() { grep -qxF "$1" <<< "$(L results)"; }
results() { L results | tr '\n' '|'; }
# settings → font: Enter on a submenu row types its prefix and keeps the launcher open.
L search settings
waitfor 'has "font ›"' "settings menu lacks 'font ›': $(results)"
for row in "font size ›" "look ›" "bar ›" "bar opacity ›"; do has "$row" || fail "settings menu lacks '$row': $(results)"; done
grep -q '^clock: ' <<< "$(L results)" || fail "settings menu lacks the clock toggle: $(results)"
sel() {
  local want=$1
  for _ in $(seq 0 30); do
    [[ $(L results | sed -n "$(($(L selected) + 1))p") == "$want" ]] && return 0
    $D type -k Down
  done
  fail "can't select '$want'"
}
sel "font ›"
$D type -k Return
waitfor '[[ $(L query) == "font " && $(L isOpen) == true ]]' "font › gave query '$(L query)', open=$(L isOpen)"
waitfor '[[ $(L results | head -1) == Iosevka* ]]' "font list doesn't start with Iosevka: $(results)"

# Picking a font from the list sets it and stays in the list.
mono=$(fc-list :spacing=mono family | cut -d, -f1 | grep -v '^Iosevka$' | sort | head -1)
L search "font $mono"
waitfor 'L results | grep -q "^$mono"' "font search lacks $mono: $(results)"
$D type -k Return
waitfor '[[ $(jq -r .font "$MONOLINE_CONFIG_DIR/settings.json") == "$mono" ]]' "font not set to $mono"
[[ $(L isOpen) == true ]] || fail "launcher closed after picking a font"
L close

# look: both looks, the current one marked.
L search look
waitfor 'has "fzf" && has "palette"' "look menu: $(results)"

# Toggles stay open and show the new state: the clock.
L search "settings clock"
waitfor 'L results | grep -q "^clock: 24-hour"' "clock row: $(results)"
$D type -k Return
waitfor '[[ $(jq -r .clock24 "$MONOLINE_CONFIG_DIR/settings.json") == false ]]' "clock24 not turned off"
waitfor 'L results | grep -q "^clock: 12-hour"' "clock row after toggle: $(results)"
L close

# font size
L search "font size 18"
waitfor 'has "18 px"' "font size menu: $(results)"
$D type -k Return
waitfor '[[ $(jq -r .fontSize "$MONOLINE_CONFIG_DIR/settings.json") == 18 ]]' "font size not set"
L close

# bar: hide a segment, show it again (it comes back at the end of the right group).
L search "bar clock"
waitfor 'L results | grep -q "^clock"' "bar menu lacks clock: $(results)"
$D type -k Return
waitfor '[[ $(jq -c .barRight "$MONOLINE_CONFIG_DIR/settings.json") != *clock* ]]' "clock not hidden: $(jq -c .barRight "$MONOLINE_CONFIG_DIR/settings.json")"
waitfor '[[ $($D ipc bar segments | jq .clock) == false ]]' "clock segment still on the bar"
$D type -k Return
waitfor '[[ $(jq -r ".barRight[-1]" "$MONOLINE_CONFIG_DIR/settings.json") == clock ]]' "clock not shown again"
# ^⇧k / ^⇧j move it within its group (plain ^k / ^j move the selection instead).
$D type -M ctrl -M shift k -m shift -m ctrl
waitfor '[[ $(jq -r ".barRight[-2]" "$MONOLINE_CONFIG_DIR/settings.json") == clock ]]' "^⇧k didn't move clock earlier: $(jq -c .barRight "$MONOLINE_CONFIG_DIR/settings.json")"
$D type -M ctrl -M shift j -m shift -m ctrl
waitfor '[[ $(jq -r ".barRight[-1]" "$MONOLINE_CONFIG_DIR/settings.json") == clock ]]' "^⇧j didn't move clock back"
L close

# power: reboot and shut down ask for a second Enter (only the first is pressed here).
L search power
for row in lock suspend "log out" reboot "shut down"; do waitfor "has '$row'" "power menu lacks '$row': $(results)"; done
L search "power reboot"
waitfor '[[ $(L results | head -1) == reboot ]]' "power reboot: $(results)"
$D type -k Return
waitfor '[[ $(L results | head -1) == "reboot: enter again to confirm" ]]' "reboot not armed: $(results)"
[[ $(L isOpen) == true ]] || fail "launcher closed on the first Enter on reboot"
L close
L search "power reboot"
waitfor '[[ $(L results | head -1) == reboot ]]' "reboot still armed after closing: $(results)"
L close

# screenshot rows when grim and slurp are installed.
if command -v grim > /dev/null && command -v slurp > /dev/null; then
  L search screenshot
  waitfor 'has "region → clipboard"' "screenshot menu: $(results)"
  has "screen → clipboard" || fail "screenshot menu lacks 'screen → clipboard': $(results)"
  L close
fi
errors
echo "PASS t10"
