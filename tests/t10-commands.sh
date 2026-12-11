#!/usr/bin/env bash
# The menu: levels, Esc/Backspace back, the current choice preselected, toggles that show their state,
# bar segments, the power confirm, search below a level, and commands in run mode.
set -euo pipefail
cd "$(dirname "$0")/.."
source tests/lib.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t10-config MONOLINE_STATE_DIR=$PWD/.dev/t10-state

rm -rf "$MONOLINE_CONFIG_DIR" "$MONOLINE_STATE_DIR"
$D run
sleep 1

has() { grep -qxF "$1" <<< "$(L results)"; }
results() { L results | tr '\n' '|'; }
path() { $D ipc debug menuPath; }
cur() { L results | sed -n "$(($(L selected) + 1))p"; }
badge() { $D ipc debug resultBadges | sed -n "$(($(L selected) + 1))p"; }
sel() {
  local want=$1
  for _ in $(seq 0 30); do
    [[ $(cur) == "$want" ]] && return 0
    $D type -k Down
  done
  fail "can't select '$want': $(results)"
}
json() { jq -r "$1" "$MONOLINE_CONFIG_DIR/settings.json"; }

# search: works on the very first open, before the launcher has been built.
L search power
waitfor '[[ $(L isOpen) == true && $(L query) == power ]]' "search power: open=$(L isOpen) query='$(L query)'"
L close

# The top level: a handful of nouns, system last; works before the launcher exists too.
L menu ""
waitfor '[[ $(L isOpen) == true && $($D ipc debug mode) == menu ]]' "menu did not open"
for row in style toggle bar notifications system; do waitfor "has '$row'" "top level lacks '$row': $(results)"; done
[[ $(L results | tail -1) == system ]] || fail "system is not last: $(results)"
[[ $(L query) == "" ]] || fail "menu opened with a query"

# Enter opens a level; a list of choices opens on the current one.
sel style
$D type -k Return
waitfor '[[ $(path) == style && $(cur) == font ]]' "style: path='$(path)' at '$(cur)'"
for row in "font size" "launcher look" "bar opacity"; do has "$row" || fail "style lacks '$row': $(results)"; done
[[ $(badge) == "Iosevka ›" ]] || fail "font row badge: '$(badge)'"
sel "launcher look"
$D type -k Return
waitfor '[[ $(path) == style/look ]]' "look: path='$(path)'"
waitfor '[[ $(cur) == fzf && $(badge) == current ]]' "look list not on the current look: at '$(cur)' ($(badge))"
# Esc goes back a level, onto the row you came from; Backspace on an empty query does too.
$D type -k Escape
waitfor '[[ $(path) == style && $(cur) == "launcher look" ]]' "Esc: path='$(path)' at '$(cur)'"
$D type -k BackSpace
waitfor '[[ $(path) == "" && $(cur) == style ]]' "Backspace: path='$(path)' at '$(cur)'"
[[ $(L isOpen) == true ]] || fail "Backspace closed the menu"
$D type -k Escape
waitfor '[[ $(L isOpen) == false ]]' "Esc at the top did not close"

# The same key opens and closes a level.
L menu system
waitfor '[[ $(path) == system ]]' "menu system: path='$(path)'"
L menu system
waitfor '[[ $(L isOpen) == false ]]' "menu system again did not close"

# Picking a font sets it and stays in the list.
mono=$(fc-list :spacing=mono family | cut -d, -f1 | grep -v '^Iosevka$' | sort | head -1)
L menu style/font
waitfor '[[ $(cur) == Iosevka ]]' "font list not on Iosevka: at '$(cur)'"
$D type "$mono"
waitfor '[[ $(L results | head -1) == "$mono" ]]' "font search lacks $mono: $(results)"
$D type -k Return
waitfor '[[ $(json .font) == "$mono" ]]' "font not set to $mono"
[[ $(L isOpen) == true ]] || fail "launcher closed after picking a font"
L close

L menu "style/font size"
$D type 18
waitfor '[[ $(cur) == "18 px" ]]' "font size list: $(results)"
$D type -k Return
waitfor '[[ $(json .fontSize) == 18 ]]' "font size not set"
L close

# Toggles say on/off on the right and stay open.
L menu toggle
sel "24-hour clock"
[[ $(badge) == on ]] || fail "clock toggle badge: '$(badge)'"
$D type -k Return
waitfor '[[ $(json .clock24) == false ]]' "clock24 not turned off"
waitfor '[[ $(cur) == "24-hour clock" && $(badge) == off ]]' "clock row after toggle: at '$(cur)' ($(badge))"
L close

# bar: a segment's level hides and shows it (it comes back at the end of the right group).
L menu bar/clock
waitfor '[[ $(cur) == hide ]]' "clock level: $(results)"
$D type -k Return
waitfor '[[ $(json .barRight) != *clock* ]]' "clock not hidden: $(jq -c .barRight "$MONOLINE_CONFIG_DIR/settings.json")"
waitfor '[[ $($D ipc bar segments | jq .clock) == false ]]' "clock segment still on the bar"
waitfor '[[ $(cur) == show ]]' "row after hiding: $(results)"
$D type -k Return
waitfor '[[ $(json '.barRight[-1]') == clock ]]' "clock not shown again"
L close
# On the bar level, ^⇧k / ^⇧j move the selected segment within its group without opening it.
L menu bar
sel clock
$D type -M ctrl -M shift k -m shift -m ctrl
waitfor '[[ $(json '.barRight[-2]') == clock ]]' "^⇧k didn't move clock earlier: $(jq -c .barRight "$MONOLINE_CONFIG_DIR/settings.json")"
$D type -M ctrl -M shift j -m shift -m ctrl
waitfor '[[ $(json '.barRight[-1]') == clock ]]' "^⇧j didn't move clock back"
[[ $(path) == bar ]] || fail "^⇧k opened the segment: path='$(path)'"
L close

# system: reboot and shut down ask for a second Enter (only the first is pressed here).
L menu system
for row in lock suspend "log out" reboot "shut down"; do waitfor "has '$row'" "system lacks '$row': $(results)"; done
[[ $(L results | tail -1) == "shut down" ]] || fail "shut down is not last: $(results)"
sel reboot
$D type -k Return
waitfor '[[ $(cur) == reboot && $(badge) == "enter again" ]]' "reboot not armed: at '$(cur)' ($(badge))"
[[ $(L isOpen) == true ]] || fail "launcher closed on the first Enter on reboot"
L close
L menu system
sel reboot
[[ $(badge) == "" ]] || fail "reboot still armed after closing: '$(badge)'"
L close

# Typing in the menu searches everything below the level.
L menu ""
$D type reboot
waitfor '[[ $(L results | head -1) == reboot ]]' "menu search reboot: $(results)"
L close

# Run mode: a command shows when the query starts it, its alias, or its level ("power reboot");
# short app searches stay clean.
L search "power reboot"
waitfor '[[ $(L results | head -1) == reboot ]]' "run 'power reboot': $(results)"
L close
L search "fi"
waitfor '[[ $(L query) == fi ]]' "query fi"
sleep 0.3
[[ $($D ipc debug resultIds) != *cmd:* ]] || fail "'fi' shows commands: $(results)"
L close
# A level found in run mode opens the menu there.
L search "font size"
waitfor '[[ $(L results | head -1) == "font size" ]]' "run 'font size': $(results)"
$D type -k Return
waitfor '[[ $($D ipc debug mode) == menu && $(path) == "style/font size" ]]' "Enter on a level: mode=$($D ipc debug mode) path='$(path)'"
L close

# Arrows: → opens the selected level, ← goes back to it; → on a leaf does nothing; with a query they
# move the cursor, except → at its end on a level.
L menu ""
waitfor '[[ $(L isOpen) == true && $(path) == "" ]]' "menu did not open"
sel style
$D type -k Right
waitfor '[[ $(path) == style ]]' "→ on style: path='$(path)'"
sel "font size"
$D type -k Right
waitfor '[[ $(path) == "style/font size" ]]' "→ on font size: path='$(path)'"
$D type -k Right
sleep 0.3
[[ $(path) == "style/font size" && $(L isOpen) == true ]] || fail "→ on a choice did something: path='$(path)'"
$D type -k Left
waitfor '[[ $(path) == style && $(cur) == "font size" ]]' "← from font size: path='$(path)' at '$(cur)'"
$D type -k Left
waitfor '[[ $(path) == "" && $(cur) == style ]]' "← from style: path='$(path)' at '$(cur)'"
$D type -k Left
sleep 0.3
[[ $(L isOpen) == true ]] || fail "← on the top level closed the menu"
$D type "syst"
waitfor '[[ $(cur) == system ]]' "search syst: $(results)"
$D type -k Left
$D type -k Right
sleep 0.3
[[ $(path) == "" ]] || fail "→ mid-query opened a level: path='$(path)'"
$D type -k Right
waitfor '[[ $(path) == system ]]' "→ at the end of 'syst': path='$(path)'"
L close

# capture rows when grim and slurp are installed.
if command -v grim > /dev/null && command -v slurp > /dev/null; then
  L menu capture
  waitfor 'has "region → clipboard"' "capture menu: $(results)"
  has "screen → clipboard" || fail "capture lacks 'screen → clipboard': $(results)"
  L close
fi
errors
echo "PASS t10"
