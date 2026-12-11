#!/usr/bin/env bash
# Pins and the screenshots level: a file pins centred, scroll zooms around the pointer, drag moves it,
# double-click closes; a region (fake slurp, real grim) pins exactly where it was and its grab goes
# with it; the menu lists the screenshots newest first, pins one with ^t and deletes one with ^x; a
# clipboard image pins with ^t too.
set -euo pipefail
cd "$(dirname "$0")/.."
source tests/lib.sh
T=$PWD/.dev/t22
export MONOLINE_CONFIG_DIR=$T/config MONOLINE_STATE_DIR=$T/state MONOLINE_CACHE_DIR=$T/cache
export XDG_CONFIG_HOME=$T/xdg PATH=$PWD/tests/fixtures/pin-bin:$PATH FAKE_SLURP_FILE=$T/slurp
rm -rf "$T"
mkdir -p "$T/xdg" "$T/pics/Screenshots"
echo "XDG_PICTURES_DIR=\"$T/pics\"" > "$T/xdg/user-dirs.dirs"
S=$T/pics/Screenshots
magick -size 400x300 xc:'#d08770' "$S/old.png"
magick -size 640x360 xc:'#a3be8c' "$S/mid.png"
magick -size 320x200 xc:'#81a1c1' "$S/new.png"
touch -d '3 hours ago' "$S/old.png"
touch -d '2 hours ago' "$S/mid.png"
touch -d '1 hour ago' "$S/new.png"

magick -size 320x180 xc:'#b48ead' png:- | scripts/clip-store

pins() { $D ipc debug pins; }
pin() { pins | jq -r ".[0].$1"; }
count() { $D ipc pin count; }

$D run
sleep 1
W=$(nested hyprctl monitors -j | jq '[.[] | select(.disabled | not)][0].width')
# slurp answers in global coordinates; the test monitor need not be at 0,0.
MX=$(nested hyprctl monitors -j | jq '[.[] | select(.disabled | not)][0].x')
MY=$(nested hyprctl monitors -j | jq '[.[] | select(.disabled | not)][0].y')

# A file: centred at its own size, one pixel of border round it.
$D ipc pin file "$S/old.png"
waitfor '[[ $(pin shown) == true ]]' "file pin not shown: $(pins)"
[[ $(pin w) == 402 && $(pin h) == 302 ]] || fail "file pin size $(pin w)x$(pin h), want 402x302"
[[ $(pin x) == $(((W - 402) / 2)) ]] || fail "file pin at x $(pin x), want centred $(((W - 402) / 2))"
x0=$(pin x)
y0=$(pin y)
cx=$((x0 + 201))
cy=$((y0 + 151))
# Scroll up twice over its middle: 121%, and the middle stays put.
$D pointer scroll $cx $cy -2
waitfor '[[ $(pin w) == 486 ]]' "zoomed pin is $(pin w) wide, want 486: $(pins)"
mid=$(($(pin x) + 243))
((mid >= cx - 2 && mid <= cx + 2)) || fail "zoom moved the middle from $cx to $mid"
# Drag it 120 right, 60 down.
x1=$(pin x)
y1=$(pin y)
$D pointer drag $cx $cy $((cx + 120)) $((cy + 60)) 12
waitfor '[[ $(pin x) -ge $((x1 + 110)) && $(pin x) -le $((x1 + 130)) ]]' "drag: pin at x $(pin x), want about $((x1 + 120))"
(($(pin y) >= y1 + 50 && $(pin y) <= y1 + 70)) || fail "drag: pin at y $(pin y), want about $((y1 + 60))"
$D pointer dblclick $((cx + 120)) $((cy + 60))
waitfor '[[ $(count) == 0 ]]' "double-click left $(count) pins"
[[ -f $S/old.png ]] || fail "closing a file pin removed the file"
$D pointer move 10 10

# A region: where it was, grabbed into the cache, and gone with the pin.
echo "$((MX + 100)),$((MY + 200)) 300x150" > "$FAKE_SLURP_FILE"
$D ipc pin region
waitfor '[[ $(count) == 1 && $(pin shown) == true ]]' "region pin not shown: $(pins)"
[[ $(pin x) == 99 && $(pin y) == 199 && $(pin w) == 302 && $(pin h) == 152 ]] || fail "region pin at $(pins), want 99,199 302x152"
grabbed=$(find "$T/cache/pins" -name '*.png' | head -1)
[[ -n $grabbed ]] || fail "no grab in the cache"
[[ $(magick identify -format %wx%h "$grabbed") == 300x150 ]] || fail "grab is $(magick identify -format %wx%h "$grabbed")"
$D pointer click 250 275
$D type -k Escape
waitfor '[[ $(count) == 0 ]]' "Esc left $(count) pins"
waitfor '[[ ! -e $grabbed ]]' "the grab stayed after its pin closed"
: > "$FAKE_SLURP_FILE"
$D ipc pin region
sleep 1
[[ $(count) == 0 ]] || fail "a cancelled selection pinned something"

# The screenshots level: newest first, image previews, ^t pins, ^x deletes.
L menu capture/screenshots
waitfor '[[ $($D ipc debug resultIds | head -3 | tr "\n" " ") == "cmd:shot-file:new.png cmd:shot-file:mid.png cmd:shot-file:old.png " ]]' \
  "screenshots: $($D ipc debug resultIds | tr '\n' ' ')"
[[ $(L previewImage) == "file://$S/new.png" ]] || fail "preview image '$(L previewImage)'"
grep -qx "pin on screen" <<< "$(L actionTitles)" || fail "no pin action: $(L actionTitles | tr '\n' '|')"
$D type -M ctrl t -m ctrl
waitfor '[[ $(count) == 1 && $(pin w) == 322 ]]' "^t did not pin new.png: $(pins)"
[[ $(L isOpen) == false ]] || fail "launcher stayed open after ^t"
$D ipc pin clear
waitfor '[[ $(count) == 0 ]]' "clear left $(count)"
[[ -f $S/new.png ]] || fail "clearing a file pin removed the file"
L menu capture/screenshots
waitfor '[[ $($D ipc debug resultIds | head -1) == cmd:shot-file:new.png ]]' "screenshots did not reopen"
$D type -k Down
$D type -M ctrl x -m ctrl
waitfor '[[ ! -e $S/mid.png ]]' "^x did not delete mid.png"
waitfor '[[ $($D ipc debug resultIds | tr "\n" " ") == "cmd:shot-file:new.png cmd:shot-file:old.png " ]]' \
  "after delete: $($D ipc debug resultIds | tr '\n' ' ')"
L close

# A clipboard image: ^t writes it out and pins it; the file goes with the pin.
L open clip
waitfor '[[ $(L results | head -1) == image* ]]' "clipboard: $(L results | tr '\n' '|')"
$D type -M ctrl t -m ctrl
waitfor '[[ $(count) == 1 && $(pin w) == 322 && $(pin h) == 182 ]]' "^t on a clipboard image: $(pins)"
f=$(find "$T/cache/pins" -name 'clip-*.png' | head -1)
[[ -n $f ]] || fail "no clipboard pin file"
$D ipc pin clear
waitfor '[[ ! -e $f ]]' "the clipboard pin's file stayed"
errors
echo "PASS t22"
