#!/usr/bin/env bash
# Task 2: bar renders, workspace focus works via Lua dispatch, long titles never overlap the right side.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export HAIRLINE_CONFIG_DIR=$PWD/.dev/t2-config HAIRLINE_STATE_DIR=$PWD/.dev/t2-state
fail() { echo "FAIL: $*"; exit 1; }
nested() { (set -a; source .dev/nested.env; "$@"); }

$D run
sleep 2
$D log | grep -E 'ReferenceError|TypeError|is not a type|Cannot assign|Unable to assign' && fail "QML errors in log"

$D ipc wm focus 3; sleep 0.4
[[ $(nested hyprctl activeworkspace -j | jq .id) == 3 ]] || fail "wm focus 3 did not switch workspace"
$D ipc wm focus 1; sleep 0.4

$D shot .dev/t2.png
line=$(magick .dev/t2.png -format '%[hex:p{1300,28}]' info:)
[[ ${line,,} == 414b50* ]] || fail "bar hairline at y=28 is #$line, want #414b50"

# Review Focus 3: a 200-char title must not reach the right-hand segments.
long=$(printf 'very-long-window-title-%.0s' {1..9})
nested setsid kitty --class t2long --title "$long" -e sleep 30 >/dev/null 2>&1 &
for _ in $(seq 1 40); do [[ $($D ipc bar titleText) == *very-long* ]] && break; sleep 0.25; done
[[ $($D ipc bar titleText) == *very-long* ]] || fail "title did not update to the long window"
read -r tr rl < <($D ipc bar layout | jq -r '"\(.titleRight) \(.rightLeft)"')
(( tr <= rl )) || fail "title right edge $tr overlaps right group at $rl"
# Kill by pid: a polite close makes kitty ask "are you sure?" while sleep runs.
kpid=$(nested hyprctl clients -j | jq -r '.[] | select(.class == "t2long") | .pid')
[[ -n $kpid ]] && kill "$kpid"

# Titles are plain text: "<b>aaaa</b>" is 11 characters wide like "aaaaaaaaaaa", not 4 bold ones.
titlewidth() { local want=$1 i; for i in $(seq 1 40); do [[ $($D ipc bar titleText) == "$want" ]] && break; sleep 0.25; done
  [[ $($D ipc bar titleText) == "$want" ]] || fail "title did not become '$want'"; $D ipc bar layout | jq .titleTextWidth; }
nested setsid kitty --class t2plain --title "aaaaaaaaaaa" -e sleep 30 >/dev/null 2>&1 &
w1=$(titlewidth "aaaaaaaaaaa")
nested setsid kitty --class t2markup --title "<b>aaaa</b>" -e sleep 30 >/dev/null 2>&1 &
w2=$(titlewidth "<b>aaaa</b>")
for c in t2plain t2markup; do kpid=$(nested hyprctl clients -j | jq -r --arg c $c '.[] | select(.class == $c) | .pid'); [[ -n $kpid ]] && kill "$kpid"; done
(( w2 >= w1 - 2 )) || fail "title '<b>aaaa</b>' rendered as markup: width $w2 vs $w1 for 11 plain chars"
echo "PASS t2-bar"
