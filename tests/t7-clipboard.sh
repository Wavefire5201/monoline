#!/usr/bin/env bash
# Task 7: clipboard mode lists text, image (with thumbnail) and link entries from cliphist, filters,
# and Enter copies the entry (checked with wl-paste on the nested display). Uses a private cliphist DB
# and cache dir. The link card needs the network; without it that check is skipped, not failed.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export HAIRLINE_CONFIG_DIR=$PWD/.dev/t7-config HAIRLINE_STATE_DIR=$PWD/.dev/t7-state HAIRLINE_CACHE_DIR=$PWD/.dev/t7-cache
export CLIPHIST_DB_PATH=$PWD/.dev/t7-clip/db
fail() { echo "FAIL: $*"; exit 1; }
L() { $D ipc launcher "$@"; }
waitfor() { local cond=$1 msg=$2 n=${3:-40}; for _ in $(seq 1 "$n"); do eval "$cond" && return 0; sleep 0.25; done; fail "$msg"; }
errors() { $D log | grep -E 'ReferenceError|TypeError|is not a type|Cannot assign|Unable to assign|is not defined' && fail "QML errors in log" || true; }

rm -rf .dev/t7-clip "$HAIRLINE_CACHE_DIR" "$HAIRLINE_STATE_DIR"; mkdir -p .dev/t7-clip
printf 'hello from hairline\nsecond line' | cliphist store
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
waitfor '[[ -n $(fd -e png . "$HAIRLINE_CACHE_DIR/clip" 2>/dev/null) ]]' "no image thumbnail written"

# Link card (network).
if curl -s --max-time 5 -o /dev/null https://example.com/; then
  waitfor '[[ $(L results | sed -n 2p) == "Example Domain" ]]' "link card title never arrived: $(L results | sed -n 2p)" 60
else
  echo "SKIP link card: no network"
fi
$D ipc settings setLauncherLook palette
L close; L open clip
waitfor '[[ $(L isOpen) == true ]]' "palette clip did not open"
sleep 1
$D shot .dev/t7-palette.png
$D ipc settings setLauncherLook fzf
L close; L open clip
waitfor '[[ $(L isOpen) == true ]]' "fzf clip did not open"
$D type -k Down
sleep 0.6
$D shot .dev/t7-fzf.png

# Filter and copy.
$D type 'hello'
waitfor '[[ $(L results | head -1) == "hello from hairline"* ]]' "filter did not find the text entry"
$D type -k Return
waitfor '[[ $(L isOpen) == false ]]' "launcher stayed open after copying"
# The copy runs detached (cliphist decode | wl-copy), so give it a moment.
paste() { (source .dev/nested.env; WAYLAND_DISPLAY=$WAYLAND_DISPLAY timeout 3 wl-paste --no-newline 2>/dev/null) || true; }
waitfor '[[ $(paste) == $'"'"'hello from hairline\nsecond line'"'"' ]]' "clipboard holds '$(paste)'" 8

# The run mode shows clipboard matches under their own section.
L toggle
waitfor '[[ $(L isOpen) == true ]]' "launcher did not open"
$D type 'hello from'
waitfor '[[ $(L results) == *"hello from hairline"* ]]' "run mode did not include the clipboard match"
$D type -k Escape
# Deleting an image entry deletes its thumbnail; thumbnails of entries gone from cliphist are pruned.
thumbs() { fd -e png . "$HAIRLINE_CACHE_DIR/clip" 2>/dev/null | wc -l; }
magick -size 64x64 xc:'#d699b6' png:- | cliphist store
L open clip
waitfor '[[ $(thumbs) == 2 ]]' "want 2 thumbnails, have $(thumbs)"
waitfor '[[ $(L results | head -1) == image* ]]' "newest row should be the new image: $(L results | head -1)"
$D type -M ctrl k -m ctrl; sleep 0.3; $D type -k Down; $D type -k Return
waitfor '[[ $(thumbs) == 1 ]]' "deleting the image left its thumbnail ($(thumbs) thumbnails)"
[[ $(cliphist list | grep -c 'binary data') == 1 ]] || fail "image entry not deleted from cliphist"
L close
cliphist list | grep -F 'binary data' | cliphist delete
L open clip
waitfor '[[ $(thumbs) == 0 ]]' "thumbnail of an entry gone from cliphist was not pruned"
L close

# ^k stays open while a background refresh (a thumbnail landing) rebuilds the list underneath; Esc then
# closes only the actions list. A slow `magick` on PATH makes the thumbnail land after ^k every time.
mkdir -p .dev/slowbin
printf '#!/bin/sh\nsleep 1.5\nexec /usr/bin/magick "$@"\n' > .dev/slowbin/magick; chmod +x .dev/slowbin/magick
PATH=$PWD/.dev/slowbin:$PATH $D run
magick -size 320x180 xc:'#a7c080' png:- | cliphist store
L open clip
waitfor '[[ $(L results | head -1) == image* ]]' "new image row missing: $(L results | head -1)"
$D type -M ctrl k -m ctrl
waitfor '[[ $(L actionsOpen) == true ]]' "^k did not open the actions list"
waitfor '[[ $(thumbs) == 1 ]]' "thumbnail never written" 40
sleep 0.6
[[ $(L actionsOpen) == true ]] || fail "^k actions closed by a background refresh"
$D type -k Escape
[[ $(L isOpen) == true && $(L actionsOpen) == false ]] || fail "Esc should close the actions list only"
L close

errors
echo "PASS t7-clipboard"
