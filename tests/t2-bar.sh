#!/usr/bin/env bash
# Bar renders, workspace focus works via Lua dispatch, long titles never overlap the right side.
set -euo pipefail
cd "$(dirname "$0")/.."
source tests/lib.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t2-config MONOLINE_STATE_DIR=$PWD/.dev/t2-state

$D run
sleep 2
$D log | grep -E 'ReferenceError|TypeError|is not a type|Cannot assign|Unable to assign' && fail "QML errors in log"

$D ipc wm focus 3
sleep 0.4
[[ $(nested hyprctl activeworkspace -j | jq .id) == 3 ]] || fail "wm focus 3 did not switch workspace"
$D ipc wm focus 1
sleep 0.4

# Park the pointer mid-screen: over the bar it would count as ink (and hover segments).
nested hyprctl dispatch 'hl.dsp.cursor.move({ x = 4280, y = 700 })' > /dev/null
$D shot .dev/t2.png
# Bottom bar: 32 px of content under a 1 px hairline at y=1407 on the 1440 px test output.
line=$(magick .dev/t2.png -format '%[hex:p{1300,1407}]' info:)
[[ ${line,,} == 414b50* ]] || fail "bar hairline at y=1407 is #$line, want #414b50"
# Every segment's text is centred on the bar.
python3 tests/bar-align.py .dev/t2.png 1408 32 > .dev/t2-align.txt || fail "segments off centre: $(grep BAD .dev/t2-align.txt)"

# Tray drawer: collapsed to dots, opens (and pins) on click, then collapses.
if [[ $($D ipc bar tray | jq .count) -gt 0 ]]; then
  [[ $($D ipc bar tray | jq -r '"\(.open) \(.w)"') == "false 0" ]] || fail "tray not collapsed at startup: $($D ipc bar tray)"
  $D ipc bar trayToggle
  for _ in $(seq 1 20); do
    [[ $($D ipc bar tray | jq .w) == 1 ]] && break
    sleep 0.1
  done
  [[ $($D ipc bar tray | jq -r '"\(.open) \(.pinned) \(.w)"') == "true true 1" ]] || fail "tray did not open: $($D ipc bar tray)"
  $D ipc bar trayToggle
  sleep 0.6
  [[ $($D ipc bar tray | jq -r '"\(.open) \(.w)"') == "false 0" ]] || fail "tray did not collapse: $($D ipc bar tray)"
else
  echo "SKIP tray drawer: no tray items on this bus"
fi

# Calendar: opens on the clock, changes month, closes.
$D ipc bar calendarToggle
sleep 0.4
[[ $($D ipc bar calendar | jq -r '"\(.open) \(.visible)"') == "true true" ]] || fail "calendar did not open: $($D ipc bar calendar)"
m=$($D ipc bar calendar | jq .month)
$D ipc bar calendarShift 1
[[ $($D ipc bar calendar | jq .month) == $(((m + 1) % 12)) ]] || fail "calendar did not move a month"
$D shot .dev/t2-cal.png
$D ipc bar calendarToggle
sleep 0.3
[[ $($D ipc bar calendar | jq .open) == false ]] || fail "calendar did not close"

# Volume reads as a percentage of the real default sink ("vol 45%", or "vol muted").
want=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk '{ if ($3 == "[MUTED]") print "vol muted"; else printf "vol %d%%\n", $2 * 100 + 0.5 }')
[[ $($D ipc bar volText) == "$want" ]] || fail "volume segment '$($D ipc bar volText)', want '$want'"

# Bluetooth stays out of the bar while the adapter is off; its commands are in the launcher either way.
# Read-only: the adapter is the real one (system bus), so the test never toggles it.
if [[ $(bluetoothctl show 2> /dev/null | awk '/Powered:/ {print $2}') == no ]]; then
  [[ $($D ipc bar segment bt) == false ]] || fail "bluetooth segment shown while the adapter is off"
fi
$D ipc launcher open ""
sleep 0.6
$D type 'bluetooth'
for _ in $(seq 1 20); do
  [[ $($D ipc launcher results) == *"bluetooth: turn "* ]] && break
  sleep 0.1
done
[[ $($D ipc launcher results) == *"bluetooth: turn "* ]] || fail "no bluetooth command: $($D ipc launcher results | head -3 | tr '\n' '|')"
$D ipc launcher close

# System overview: opens on the cpu/mem segment with disks, load and a network rate, then closes.
$D ipc bar sysToggle
waitfor '[[ $($D ipc bar sys | jq -r ".open and (.info.disks | any(.mount == \"/\")) and (.info.rx != null)") == true ]]' \
  "overview missing disks or net rate: $($D ipc bar sys | jq -c '{open, disks: (.info.disks | length), rx: .info.rx}')"
[[ $($D ipc bar sys | jq '.info.load | length') == 3 ]] || fail "overview has no load average"
$D shot .dev/t2-sys.png
$D ipc bar sysToggle
sleep 0.3
[[ $($D ipc bar sys | jq .open) == false ]] || fail "overview did not close"

# A 200-char title must not reach the right-hand segments.
long=$(printf 'very-long-window-title-%.0s' {1..9})
nested setsid kitty --class t2long --title "$long" -e sleep 30 > /dev/null 2>&1 &
for _ in $(seq 1 40); do
  [[ $($D ipc bar titleText) == *very-long* ]] && break
  sleep 0.25
done
[[ $($D ipc bar titleText) == *very-long* ]] || fail "title did not update to the long window"
read -r tr rl < <($D ipc bar layout | jq -r '"\(.titleRight) \(.rightLeft)"')
((tr <= rl)) || fail "title right edge $tr overlaps right group at $rl"
# Kill by pid: a polite close makes kitty ask "are you sure?" while sleep runs.
kpid=$(nested hyprctl clients -j | jq -r '.[] | select(.class == "t2long") | .pid')
[[ -n $kpid ]] && kill "$kpid"

# Titles are plain text: "<b>aaaa</b>" is 11 characters wide like "aaaaaaaaaaa", not 4 bold ones.
titlewidth() {
  local want=$1
  for _ in $(seq 1 40); do
    [[ $($D ipc bar titleText) == "$want" ]] && break
    sleep 0.25
  done
  [[ $($D ipc bar titleText) == "$want" ]] || fail "title did not become '$want'"
  $D ipc bar layout | jq .titleTextWidth
}
nested setsid kitty --class t2plain --title "aaaaaaaaaaa" -e sleep 30 > /dev/null 2>&1 &
w1=$(titlewidth "aaaaaaaaaaa")
nested setsid kitty --class t2markup --title "<b>aaaa</b>" -e sleep 30 > /dev/null 2>&1 &
w2=$(titlewidth "<b>aaaa</b>")
for c in t2plain t2markup; do
  kpid=$(nested hyprctl clients -j | jq -r --arg c $c '.[] | select(.class == $c) | .pid')
  [[ -n $kpid ]] && kill "$kpid"
done
((w2 >= w1 - 2)) || fail "title '<b>aaaa</b>' rendered as markup: width $w2 vs $w1 for 11 plain chars"
# Dragging reorders: a drop lands in the gap nearest the pointer, in any group.
cfg() { jq -c ".$1" "$MONOLINE_CONFIG_DIR/settings.json"; }
[[ $($D ipc debug dropAt clock 0) == '{"side":"left","index":0}' ]] || fail "drop at x=0: $($D ipc debug dropAt clock 0)"
$D ipc debug dragTo clock 0
waitfor '[[ $(cfg barLeft) == '"'"'["clock","workspaces","media"]'"'"' ]]' "clock not first on the left: $(cfg barLeft)"
[[ $($D ipc debug dropAt workspaces 5000) == "{\"side\":\"right\",\"index\":$(cfg barRight | jq length)}" ]] ||
  fail "drop at the right edge: $($D ipc debug dropAt workspaces 5000)"
waitfor '[[ $($D ipc bar segments | jq .clock) == true ]]' "clock hidden after the move"
$D ipc debug dragTo clock 5000
waitfor '[[ $(cfg barRight | jq -r ".[-1]") == clock && $(cfg barLeft) == '"'"'["workspaces","media"]'"'"' ]]' "clock not back at the end: $(cfg barLeft) $(cfg barRight)"
# Either side of tray's middle: before it, or after it (and after any hidden segment that follows).
x=$($D ipc debug segX tray)
[[ $($D ipc debug dropAt clock $((x - 1))) == '{"side":"right","index":0}' ]] || fail "drop before tray: $($D ipc debug dropAt clock $((x - 1)))"
after=$($D ipc debug dropAt clock $((x + 1)))
[[ $(jq -r .side <<< "$after") == right && $(jq .index <<< "$after") -ge 1 ]] || fail "drop after tray: $after"

# The same with a real pointer: press on clock, drag it to the bar's left end, let go. A plain click
# (no movement) still reaches the segment: it opens the calendar and moves nothing.
by=1432
$D pointer drag "$($D ipc debug segX clock)" $by 4 $by 30
waitfor '[[ $(cfg barLeft | jq -r ".[0]") == clock ]]' "pointer drag didn't move clock first: $(cfg barLeft)"
$D pointer drag "$($D ipc debug segX clock)" $by 2555 $by 30
waitfor '[[ $(cfg barRight | jq -r ".[-1]") == clock ]]' "pointer drag didn't move clock back: $(cfg barRight)"
before=$(cfg barRight)
$D pointer click "$($D ipc debug segX clock)" $by
waitfor '[[ $($D ipc debug calendar | jq .open) == true ]]' "a click on clock didn't open the calendar"
[[ $(cfg barRight) == "$before" ]] || fail "a click moved segments: $(cfg barRight)"
$D type -k Escape
$D pointer move 1280 600

echo "PASS t2-bar"
