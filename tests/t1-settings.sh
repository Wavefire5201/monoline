#!/usr/bin/env bash
# Shell loads cleanly; settings persist; fonts are picked by family from what's installed, with
# Iosevka bundled; existing settings survive startup.
set -euo pipefail
cd "$(dirname "$0")/.."
source tests/lib.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t1-config MONOLINE_STATE_DIR=$PWD/.dev/t1-state
cfg() { jq -r ".$1" "$MONOLINE_CONFIG_DIR/settings.json"; }
waitfam() {
  local want=$1
  for _ in $(seq 1 30); do
    [[ $($D ipc settings activeFamily) == "$want" ]] && return 0
    sleep 0.1
  done
  fail "active family '$($D ipc settings activeFamily)', want '$want' (font $($D ipc settings getFont))"
}

# Settings already on disk survive startup (an old font id is read as the family it meant).
rm -rf "$MONOLINE_CONFIG_DIR" "$MONOLINE_STATE_DIR"
mkdir -p "$MONOLINE_CONFIG_DIR"
echo '{"aiCollector": "/nowhere/c.py", "barOpacity": 0.5, "font": "iosevka"}' > "$MONOLINE_CONFIG_DIR/settings.json"
$D run
sleep 1.5
$D log | grep -E 'ReferenceError|TypeError|is not a type|Cannot assign' && fail "QML errors in log"
[[ $(cfg aiCollector) == /nowhere/c.py && $(cfg barOpacity) == 0.5 ]] || fail "startup rewrote settings: $(cat "$MONOLINE_CONFIG_DIR/settings.json")"
if grep -qx 'Iosevka Nerd Font' <<< "$(fc-list : family | tr ',' '\n')"; then waitfam "Iosevka Nerd Font"; fi

# Any installed family; unknown ones are refused.
mono=$(fc-list :spacing=mono family | cut -d, -f1 | grep -v '^Iosevka$' | sort | head -1)
$D ipc settings setFont "$mono"
sleep 0.5
[[ $(cfg font) == "$mono" ]] || fail "font not persisted: $(cfg font)"
waitfam "$mono"
$D ipc settings setFont nope || true
sleep 0.3
[[ $(cfg font) == "$mono" ]] || fail "unknown font was accepted"
grep -q 'unknown font "nope"' <<< "$($D log)" || fail "no warning for unknown font"

# The bundled Iosevka (when no system font has that family).
$D ipc settings setFont Iosevka
waitfam Iosevka
[[ $($D ipc settings listFonts | head -1) == Iosevka ]] || fail "listFonts doesn't start with Iosevka"
grep -qxF "$mono" <<< "$($D ipc settings listFonts)" || fail "listFonts lacks $mono"
# Fonts that can't set English text (emoji, symbols) aren't offered: picking one garbles every label.
emoji=$(fc-list ':lang=und-zsye' family | head -1 | cut -d, -f1)
if [[ -n $emoji ]] && ! grep -qxF "$emoji" <<< "$(fc-list ':lang=en' family | tr ',' '\n')"; then
  sleep 1 # the text-font list loads in the background on first use
  ! grep -qxF "$emoji" <<< "$($D ipc settings listFonts)" || fail "listFonts offers the non-text font $emoji"
fi

$D ipc settings setLauncherLook palette
sleep 0.5
[[ $(cfg launcherLook) == palette ]] || fail "launcherLook not persisted"

# Without its file, the bundled font falls back to monospace, not to a proportional font.
if ! grep -qx Iosevka <<< "$(fc-list : family | tr ',' '\n')"; then
  MONOLINE_FONT_DIR=$PWD/.dev/no-fonts/ $D run
  sleep 1.5
  [[ $($D ipc settings activeFamily) == monospace ]] || fail "missing font file → '$($D ipc settings activeFamily)'"
fi
echo "PASS t1-settings"
