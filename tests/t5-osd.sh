#!/usr/bin/env bash
# Task 5: no OSD at startup; a default-sink volume change shows it and it hides after ~1.2 s.
# Touches the real default sink by 1% and restores the exact value. Mute is never toggled (live calls).
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t5-config MONOLINE_STATE_DIR=$PWD/.dev/t5-state
fail() {
  echo "FAIL: $*"; exit 1
}
osd() { $D ipc osd visible; }
# Hex colours within 6 per channel (compositor fades and blending round).
near() {
  local a=${1,,} b=$2 i
  for i in 0 2 4; do
    ((${#a} >= 6)) || return 1
    local d=$((16#${a:i:2} - 16#${b:i:2}))
    ((d >= -6 && d <= 6)) || return 1
  done
}

orig=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk '{print $2}')
restore() { wpctl set-volume @DEFAULT_AUDIO_SINK@ "$orig"; }
trap restore EXIT

$D run
for _ in $(seq 1 8); do
  [[ $(osd) == false ]] || fail "OSD shown at startup"
  sleep 0.25
done

wpctl set-volume @DEFAULT_AUDIO_SINK@ 1%+
for _ in $(seq 1 20); do
  [[ $(osd) == true ]] && break
  sleep 0.05
done
[[ $(osd) == true ]] || fail "OSD did not show on a volume change"
[[ $($D ipc osd text) == vol* ]] || fail "OSD text '$($D ipc osd text)'"
$D shot .dev/t5-osd.png
sleep 1.6
[[ $(osd) == false ]] || fail "OSD still up 1.6 s after the change"

# Changes made on the bar itself (wheel, click to mute) show no OSD: the bar's meter already shows them.
# Scrolls the real sink up one step and back, through the bar's own handler.
before=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk '{print $2}')
dir=1
awk -v v="$before" 'BEGIN { exit !(v >= 1) }' && dir=-1 # at the cap a step up changes nothing
$D ipc osd barStep $dir
sleep 0.4
[[ $(wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk '{print $2}') != "$before" ]] || fail "bar step did not change the volume"
[[ $(osd) == false ]] || fail "OSD shown for a volume change made on the bar"
$D ipc osd barStep $((-dir))
sleep 0.4
restore
sleep 1.6

$D ipc osd flash mic
[[ $(osd) == true && $($D ipc osd text) == mic* ]] || fail "osd flash mic"

# All four borders are drawn: a fractional box width used to cut the right one off ("vol muted").
for kind in mic vol; do
  $D ipc osd flash $kind
  sleep 0.5 # past any compositor fade-in
  read -r x y w h < <(
    source .dev/nested.env
    export HYPRLAND_INSTANCE_SIGNATURE
    hyprctl layers -j | jq -r '.["HL-TEST"].levels[][] | select(.namespace == "monoline-osd") | "\(.x - 3000) \(.y) \(.w) \(.h)"' | head -1
  )
  $D shot .dev/t5-border.png
  # Hyprland's layer geometry can lag a resize by a few px (the box is centred in the old size), so look
  # for each border within 4 px inward of the reported edge.
  edge() { # x y dx dy: first border-coloured pixel stepping (dx,dy) from (x,y), up to 5 steps
    local i c
    for i in 0 1 2 3 4; do
      c=$(magick .dev/t5-border.png -format "%[hex:p{$(($1 + i * $3)),$(($2 + i * $4))}]" info:)
      near "$c" a7c080 || near "$c" e67e80 && return 0
    done; return 1
  }
  edge $((x + w - 1)) $((y + h / 2)) -1 0 || fail "$kind OSD right border missing near $((x + w - 1)),$((y + h / 2)) (box ${w}x${h})"
  edge "$x" $((y + h / 2)) 1 0 || fail "$kind OSD left border missing near $x (box ${w}x${h})"
  edge $((x + w / 2)) $((y + h - 1)) 0 -1 || fail "$kind OSD bottom border missing (box ${w}x${h})"
done
echo "PASS t5-osd"
