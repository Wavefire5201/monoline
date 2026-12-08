#!/usr/bin/env bash
# Task 5: no OSD at startup; a default-sink volume change shows it and it hides after ~1.2 s.
# Touches the real default sink by 1% and restores the exact value. Mute is never toggled (live calls).
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export HAIRLINE_CONFIG_DIR=$PWD/.dev/t5-config HAIRLINE_STATE_DIR=$PWD/.dev/t5-state
fail() { echo "FAIL: $*"; exit 1; }
osd() { $D ipc osd visible; }

orig=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk '{print $2}')
restore() { wpctl set-volume @DEFAULT_AUDIO_SINK@ "$orig"; }
trap restore EXIT

$D run
for _ in $(seq 1 8); do [[ $(osd) == false ]] || fail "OSD shown at startup"; sleep 0.25; done

wpctl set-volume @DEFAULT_AUDIO_SINK@ 1%+
for _ in $(seq 1 20); do [[ $(osd) == true ]] && break; sleep 0.05; done
[[ $(osd) == true ]] || fail "OSD did not show on a volume change"
[[ $($D ipc osd text) == vol* ]] || fail "OSD text '$($D ipc osd text)'"
$D shot .dev/t5-osd.png
sleep 1.6
[[ $(osd) == false ]] || fail "OSD still up 1.6 s after the change"

$D ipc osd flash mic
[[ $(osd) == true && $($D ipc osd text) == mic* ]] || fail "osd flash mic"

# All four borders are drawn: a fractional box width used to cut the right one off ("vol muted").
for kind in mic vol; do
  $D ipc osd flash $kind; sleep 0.15
  read -r x y w h < <(source .dev/nested.env; export HYPRLAND_INSTANCE_SIGNATURE
    hyprctl layers -j | jq -r '.["HL-TEST"].levels[][] | select(.namespace == "hairline-osd") | "\(.x - 3000) \(.y) \(.w) \(.h)"' | head -1)
  $D shot .dev/t5-border.png
  for px in "$((x + w - 1)) $((y + h / 2))" "$x $((y + h / 2))" "$((x + w / 2)) $((y + h - 1))"; do
    set -- $px
    c=$(magick .dev/t5-border.png -format "%[hex:p{$1,$2}]" info:)
    [[ ${c,,} == a7c080* || ${c,,} == e67e80* ]] || fail "$kind OSD border missing at $1,$2 (#$c, box ${w}x${h})"
  done
done
echo "PASS t5-osd"
