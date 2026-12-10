#!/usr/bin/env bash
# Task 7: clipboard mode lists text, image (with thumbnail) and link entries from cliphist, filters,
# and Enter pastes the entry (the copy checked with wl-paste on the nested display). Uses a private cliphist DB
# and cache dir. The link card needs the network; without it that check is skipped, not failed.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t7-config MONOLINE_STATE_DIR=$PWD/.dev/t7-state MONOLINE_CACHE_DIR=$PWD/.dev/t7-cache
export CLIPHIST_DB_PATH=$PWD/.dev/t7-clip/db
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

rm -rf .dev/t7-clip "$MONOLINE_CACHE_DIR" "$MONOLINE_STATE_DIR"
mkdir -p .dev/t7-clip
printf 'hello from monoline\nsecond line' | cliphist store
magick -size 320x180 gradient:'#1db954-#0b3d24' png:- | cliphist store
printf 'https://example.com/' | cliphist store
long='https://example.com/a/really/long/path/that/goes/on/and/on/well/past/the/preview/pane/width/index.html'
printf '%s' "$long" | cliphist store

$D run
L open clip
waitfor '[[ $(L isOpen) == true ]]' "open clip did not open the launcher"
[[ $(L mode) == clip ]] || fail "mode is '$(L mode)', want clip"
waitfor '[[ $(L results | wc -l) == 4 ]]' "want 4 clipboard rows, got: $(L results | tr '\n' '|')"
# Newest first: long link, link, image, text. A long URL stays inside the preview pane.
waitfor '[[ $(L previewFits) == true ]]' "long URL overflows the preview header" 12
[[ $(L results | sed -n 3p) == image* ]] || fail "second row should be the image: $(L results | tr '\n' '|')"
waitfor '[[ -n $(fd -e png . "$MONOLINE_CACHE_DIR/clip" 2>/dev/null) ]]' "no image thumbnail written"

# Link card (network).
if curl -s --max-time 5 -o /dev/null https://example.com/; then
  waitfor '[[ $(L results | sed -n 2p) == "Example Domain" ]]' "link card title never arrived: $(L results | sed -n 2p)" 60
else
  echo "SKIP link card: no network"
fi
$D ipc settings setLauncherLook palette
L close
L open clip
waitfor '[[ $(L isOpen) == true ]]' "palette clip did not open"
sleep 1
$D shot .dev/t7-palette.png
$D ipc settings setLauncherLook fzf
L close
L open clip
waitfor '[[ $(L isOpen) == true ]]' "fzf clip did not open"
$D type -k Down
sleep 0.6
$D shot .dev/t7-fzf.png

# Filter and copy.
$D type 'hello'
waitfor '[[ $(L results | head -1) == "hello from monoline"* ]]' "filter did not find the text entry"
$D type -k Return
waitfor '[[ $(L isOpen) == false ]]' "launcher stayed open after copying"
# The copy runs detached (cliphist decode | wl-copy), so give it a moment.
paste() { (
  source .dev/nested.env
  WAYLAND_DISPLAY=$WAYLAND_DISPLAY timeout 3 wl-paste --no-newline 2> /dev/null
) || true; }
waitfor '[[ $(paste) == $'"'"'hello from monoline\nsecond line'"'"' ]]' "clipboard holds '$(paste)'" 8
sleep 0.5 # Enter pastes: let its Ctrl+V go out before the launcher opens again

# The run mode shows clipboard matches under their own section.
L toggle
waitfor '[[ $(L isOpen) == true ]]' "launcher did not open"
$D type 'hello from'
waitfor '[[ $(L results) == *"hello from monoline"* ]]' "run mode did not include the clipboard match"
$D type -k Escape
# Deleting an image entry deletes its thumbnail; thumbnails of entries gone from cliphist are pruned.
# Open the actions list and run the one whose title starts with $1.
pick() {
  $D type -M ctrl l -m ctrl
  sleep 0.3
  waitfor '[[ $(L actionsOpen) == true ]]' "^l did not open the actions list"
  for _ in $(seq 1 12); do
    [[ $(L actionTitle) == "$1"* ]] && break
    $D type -k Down
  done
  [[ $(L actionTitle) == "$1"* ]] || fail "no '$1' action: $(L actionTitles | tr '\n' '|')"
  $D type -k Return
}
thumbs() { fd -e png -E '*.full.png' . "$MONOLINE_CACHE_DIR/clip" 2> /dev/null | wc -l; } # row thumbnails
fulls() { fd -g '*.full.png' . "$MONOLINE_CACHE_DIR/clip" 2> /dev/null | wc -l; }         # full decodes for the preview
magick -size 64x64 xc:'#d699b6' png:- | cliphist store
L open clip
waitfor '[[ $(thumbs) == 2 ]]' "want 2 thumbnails, have $(thumbs)"
waitfor '[[ $(L results | head -1) == image* ]]' "newest row should be the new image: $(L results | head -1)"
pick delete
waitfor '[[ $(thumbs) == 1 ]]' "deleting the image left its thumbnail ($(thumbs) thumbnails)"
[[ $(cliphist list | grep -c 'binary data') == 1 ]] || fail "image entry not deleted from cliphist"
L close
cliphist list | grep -F 'binary data' | cliphist delete
L open clip
waitfor '[[ $(thumbs) == 0 ]]' "thumbnail of an entry gone from cliphist was not pruned"
[[ $(fulls) == 0 ]] || fail "full-size decodes of deleted images were left behind ($(fulls))"
L close

# ^l stays open while a background refresh (a thumbnail landing) rebuilds the list underneath; Esc then
# closes only the actions list. A slow `magick` on PATH makes the thumbnail land after ^k every time.
mkdir -p .dev/slowbin
printf '#!/bin/sh\nsleep 1.5\nexec /usr/bin/magick "$@"\n' > .dev/slowbin/magick
chmod +x .dev/slowbin/magick
PATH=$PWD/.dev/slowbin:$PATH $D run
magick -size 320x180 xc:'#a7c080' png:- | cliphist store
L open clip
waitfor '[[ $(L results | head -1) == image* ]]' "new image row missing: $(L results | head -1)"
$D type -M ctrl l -m ctrl
waitfor '[[ $(L actionsOpen) == true ]]' "^l did not open the actions list"
waitfor '[[ $(thumbs) == 1 ]]' "thumbnail never written" 40
sleep 0.6
[[ $(L actionsOpen) == true ]] || fail "^l actions closed by a background refresh"
$D type -k Escape
[[ $(L isOpen) == true && $(L actionsOpen) == false ]] || fail "Esc should close the actions list only"
L close

# Vim keys: ^j/^k move, ^l opens the actions, ^h goes back.
PATH=$PWD/.dev/slowbin:$PATH $D run > /dev/null
L open clip
waitfor '[[ $(L results | wc -l) -ge 3 ]]' "want 3+ clipboard rows"
$D type -M ctrl j -m ctrl
$D type -M ctrl j -m ctrl
[[ $(L selected) == 2 ]] || fail "^j^j should select row 2, got $(L selected)"
$D type -M ctrl k -m ctrl
[[ $(L selected) == 1 ]] || fail "^k should move up to row 1, got $(L selected)"
[[ $(L actionsOpen) == false ]] || fail "^k opened the actions list"
$D type -M ctrl l -m ctrl
[[ $(L actionsOpen) == true ]] || fail "^l did not open the actions list"
$D type -M ctrl h -m ctrl
[[ $(L actionsOpen) == false && $(L isOpen) == true ]] || fail "^h should close only the actions list"
L close

# Super+V toggles: the second press closes; a press in another mode switches to the clipboard.
nested() { (
  set -a
  source .dev/nested.env
  "$@"
); }
global() { nested hyprctl dispatch "hl.dsp.global(\"monoline:$1\")" > /dev/null; }
global clipboard
waitfor '[[ $(L isOpen) == true && $(L mode) == clip ]]' "Super+V did not open the clipboard"
global clipboard
waitfor '[[ $(L isOpen) == false ]]' "a second Super+V did not close it"
L open ""
global clipboard
waitfor '[[ $(L mode) == clip && $(L isOpen) == true ]]' "Super+V from run mode did not switch to the clipboard"
L close

# Copy metadata (scripts/clip-store, the wl-paste --watch hook): when, from which app, and counts.
nested setsid kitty --class t7src -e sleep 30 > /dev/null 2>&1 &
waitfor '[[ $(nested hyprctl activewindow -j | jq -r .class) == t7src ]]' "source window did not get focus"
printf 'meta probe\nsecond line here' | nested env CLIPBOARD_STATE=data scripts/clip-store
L open clip
waitfor '[[ $(L results | head -1) == "meta probe"* ]]' "hooked entry not on top: $(L results | head -1)"
rows=$(L previewRows)
for want in '"source","t7src"' '"lines",2' '"words",5' '"chars",27'; do
  [[ $rows == *"[$want]"* ]] || fail "preview rows lack [$want]: $rows"
done
[[ $rows == *'"copied","'* ]] || fail "preview rows lack the copy time: $rows"
# Multi-line text previews with its line breaks (cliphist's list collapses them).
waitfor '[[ $(L previewText) == $'"'"'meta probe\nsecond line here'"'"' ]]' "preview text is '$(L previewText)'"
L close
kpid=$(nested hyprctl clients -j | jq -r '.[] | select(.class == "t7src") | .pid')
[[ -n $kpid ]] && kill "$kpid"

# Images: a full-size preview (not the 480 px row thumbnail) and an "edit" action that opens satty.
magick -size 1200x600 xc:'#7fbbb3' png:- | cliphist store
L open clip
waitfor '[[ $(L results | head -1) == image* ]]' "new image not on top"
waitfor '[[ $(L previewImage) == *full.png ]]' "image preview is not the full image: $(L previewImage)"
[[ $(magick identify -format %w "$(L previewImage | sed 's|^file://||')") == 1200 ]] || fail "full preview is not 1200 px wide"
[[ $(L actionTitles) == *edit* ]] || fail "image actions lack edit: $(L actionTitles)"
pick edit
waitfor '[[ -n $(nested hyprctl clients -j | jq -r ".[] | select(.class | test(\"satty\")) | .pid") ]]' "edit did not open satty" 40
spid=$(nested hyprctl clients -j | jq -r '.[] | select(.class | test("satty")) | .pid')
kill "$spid"

# Enter pastes into the window the launcher opened over (here a raw-mode terminal reading 11 bytes).
rm -f .dev/t7-pasted.txt
nested setsid kitty --class kitty-t7paste -e sh -c "stty raw -echo; head -c 11 > $PWD/.dev/t7-pasted.txt" > /dev/null 2>&1 &
waitfor '[[ $(nested hyprctl activewindow -j | jq -r .class) == kitty-t7paste ]]' "paste target did not get focus"
printf 'paste probe' | cliphist store
L open clip
waitfor '[[ $(L results | head -1) == "paste probe" ]]' "paste probe not on top: $(L results | head -1)"
$D type -k Return
waitfor '[[ $(cat .dev/t7-pasted.txt 2>/dev/null) == "paste probe" ]]' "Enter did not paste: '$(cat .dev/t7-pasted.txt 2> /dev/null)'" 20
[[ $(paste) == "paste probe" ]] || fail "paste did not leave the text on the clipboard"
# The terminal exits once it has read the paste; let it close before the launcher opens again.
waitfor '[[ -z $(nested hyprctl clients -j | jq -r ".[] | select(.class == \"kitty-t7paste\") | .pid") ]]' "paste target did not exit"

# Shortcuts run an action without opening ^l. ^x deletes and leaves the launcher open on the list.
printf 'delete me' | cliphist store
L open clip
waitfor '[[ $(L results | head -1) == "delete me" && $(L settled) == true ]]' "delete probe not on top"
$D type -M ctrl x -m ctrl
waitfor '[[ $(L results) != *"delete me"* ]]' "^x did not delete: $(L results | head -2 | tr '\n' '|')"
[[ $(L isOpen) == true ]] || fail "^x closed the launcher"
[[ $(cliphist list | grep -c 'delete me') == 0 ]] || fail "^x left the entry in cliphist"
L close

# ^s pins: a pinned entry stays first under newer copies and outlives cliphist losing it; ^s unpins.
printf 'pin me' | cliphist store
L open clip
waitfor '[[ $(L results | head -1) == "pin me" && $(L settled) == true ]]' "pin probe not on top"
$D type -M ctrl s -m ctrl
waitfor '[[ $(L previewRows) == *'"'"'["pinned"'"'"'* ]]' "^s did not pin: $(L previewRows)"
L close
printf 'newer copy' | cliphist store
L open clip
waitfor '[[ $(L results | head -1) == "pin me" && $(L results | sed -n 2p) == "newer copy" ]]' "pinned entry not first: $(L results | head -2 | tr '\n' '|')"
L close
cliphist list | grep -F 'pin me' | cliphist delete
L open clip
waitfor '[[ $(L results | head -1) == "pin me" && $(L settled) == true ]]' "pinned entry lost when cliphist dropped it: $(L results | head -1)"
$D type -k Return
waitfor '[[ $(paste) == "pin me" ]]' "pasting a pin kept only in the backup gave '$(paste)' (open=$(L isOpen) top=$(L results | head -1) pins=$(find "$MONOLINE_STATE_DIR/pins" -mindepth 1 -printf '%f '))" 8
L open clip
waitfor '[[ $(L results | head -1) == "pin me" && $(L settled) == true ]]' "pin not on top after reopening"
$D type -M ctrl s -m ctrl
waitfor '[[ $(L previewRows) != *'"'"'["pinned"'"'"'* ]]' "^s did not unpin"
L close
kpid=$(nested hyprctl clients -j | jq -r '.[] | select(.class == "kitty-t7paste") | .pid')
[[ -n $kpid ]] && kill "$kpid" 2> /dev/null || true

errors
echo "PASS t7-clipboard"
