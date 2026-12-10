#!/usr/bin/env bash
# Regenerates docs/screenshots/ in the nested dev compositor (scripts/dev-nested.sh) from fixed data: its own
# clipboard database, settings, state and session bus, so nothing from the real desktop shows up.
# Needs the network once, for the link card.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
S=$PWD/.dev/shots OUT=docs/screenshots
export MONOLINE_CONFIG_DIR=$S/config MONOLINE_STATE_DIR=$S/state MONOLINE_CACHE_DIR=$S/cache CLIPHIST_DB_PATH=$S/clip/db
L() { $D ipc launcher "$@"; }
waitfor() {
  for _ in $(seq 1 "${2:-40}"); do
    eval "$1" && return 0
    sleep 0.25
  done
  echo "timed out: $1" >&2
  exit 1
}
nested() { (
  source .dev/nested.env
  export WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE
  "$@"
); }
# shot NAME [GEOMETRY]: the whole output, or a crop of it (WxH+X+Y).
shot() {
  $D shot "$S/full.png"
  magick "$S/full.png" ${2:+-crop "$2" +repage} -strip "$OUT/$1.png"
}
open() {
  L close
  sleep 0.3
  L open "$1"
  waitfor '[[ $(L isOpen) == true && $(L settled) == true ]]'
  sleep 0.4
}

rm -rf "$S"
mkdir -p "$S/config" "$S/clip" "$OUT"
echo '{"aiCollector": ""}' > "$S/config/settings.json"

# Clipboard, oldest first.
printf 'meet by the north trailhead at 7\nbring the tent pegs' | scripts/clip-store
printf 'Rectangle {\n  color: Theme.bg\n  border { width: 1; color: Theme.line }\n}' | scripts/clip-store
printf '#a7c080' | scripts/clip-store
magick -size 960x540 radial-gradient:'#a7c080'-'#2d353b' \( -size 960x540 xc:none -stroke '#d3c6aa' -strokewidth 1 \
  -fill none -draw 'line 0,270 960,270' -draw 'line 480,0 480,540' \) -composite png:- | scripts/clip-store
printf 'https://quickshell.org/' | scripts/clip-store

$D start
$D run --dbus
# Two terminals to look at (no shell or editor config shows), and a player for the media segment
# (on the instance's private bus).
term() {
  nested hyprctl dispatch "function() hl.exec_cmd('kitty --hold --title \"$1\" sh -c \"$2\"') end" > /dev/null
  sleep 0.8
}
term "bat Bar/Bar.qml" "bat --paging=never --theme=ansi --style=numbers $PWD/Bar/Bar.qml"
term "tests/run.sh --unit" "cd $PWD && tests/run.sh --unit 2>&1 | tail -40"
$D dbus python3 tests/fixtures/fake-mpris.py Playing "slow morning" "the understory" &
mp=$!
trap 'pkill -P $mp 2>/dev/null || true' EXIT
sleep 3

shot bar-left 1280x40+0+1400
shot bar-right 1280x40+1280+1400

open clip
waitfor '[[ $(L results | head -1) != https* ]]' 80 # the link card's title has arrived
LB=1120x560+720+258                                 # the launcher and a margin
sleep 1
shot desktop
magick "$OUT/desktop.png" -resize 1600x "$OUT/desktop.png"
shot launcher-clip-link $LB
$D type -k Down
sleep 0.8
shot launcher-clip-image $LB

$D ipc settings setLauncherLook palette
open clip
$D type -k Down
sleep 0.8
shot launcher-palette $LB
$D ipc settings setLauncherLook fzf

open apps
$D type 'term'
sleep 0.8
shot launcher-apps $LB
open ''
$D type '12 km in miles'
sleep 1.5
shot launcher-calc $LB
open ''
$D type ':tree'
sleep 0.8
shot launcher-emoji $LB
open ''
$D type '?'
sleep 0.8
shot launcher-help $LB
open ''
$D type 'settings'
sleep 0.8
shot launcher-settings $LB
L close

# notify-send with actions waits for one, so it runs in the background.
$D dbus notify-send -a chat -t 10000 -A r=reply -A o=open "maya" "are you on tonight?" &
ns=$!
waitfor '[[ $($D ipc notifications toasts) == *maya* ]]'
sleep 0.5
shot toast 520x130+2060+0
kill $ns 2> /dev/null || true
$D ipc osd flash vol
sleep 0.5
shot osd 320x70+1120+1268
sleep 2
$D ipc bar calendarToggle
sleep 0.6
shot calendar 460x300+2100+1140
$D ipc bar calendarToggle
ls -la "$OUT"
