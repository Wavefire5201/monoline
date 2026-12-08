#!/usr/bin/env bash
# Task 1: shell loads cleanly; font switcher persists valid fonts and rejects unknown ones.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export HAIRLINE_CONFIG_DIR=$PWD/.dev/t1-config HAIRLINE_STATE_DIR=$PWD/.dev/t1-state
rm -rf "$HAIRLINE_CONFIG_DIR" "$HAIRLINE_STATE_DIR"
fail() { echo "FAIL: $*"; exit 1; }

$D run
sleep 1
$D log | grep -E 'ReferenceError|TypeError|is not a type|Cannot assign' && fail "QML errors in log"

$D ipc settings setFont commit
sleep 0.5
[[ $(jq -r .font "$HAIRLINE_CONFIG_DIR/settings.json") == commit ]] || fail "font not persisted"
[[ $($D ipc settings getFont) == commit ]] || fail "getFont != commit"

$D ipc settings setFont nope || true
sleep 0.3
[[ $(jq -r .font "$HAIRLINE_CONFIG_DIR/settings.json") == commit ]] || fail "unknown font was accepted"
$D log | grep -q 'unknown font "nope"' || fail "no warning for unknown font"

$D ipc settings cycleFont
[[ $($D ipc settings getFont) == paper ]] || fail "cycleFont after commit should be paper"

# The active family follows every switch once the font is loaded (bundled → bundled too).
waitfam() { local want=$1 i; for i in $(seq 1 30); do [[ $($D ipc settings activeFamily) == "$want" ]] && return 0; sleep 0.1; done
  fail "active family '$($D ipc settings activeFamily)', want '$want' (font $($D ipc settings getFont))"; }
$D ipc settings setFont iosevka; waitfam "Iosevka Nerd Font"
$D ipc settings setFont commit; waitfam "CommitMono"
$D ipc settings setFont paper; waitfam "Paper Mono"
while IFS=$'\t' read -r id _ fam; do $D ipc settings setFont "$id"; waitfam "$fam"; done < <($D ipc settings listFonts)
$D ipc settings setFont iosevka

$D ipc settings setLauncherLook palette
sleep 0.5
[[ $(jq -r .launcherLook "$HAIRLINE_CONFIG_DIR/settings.json") == palette ]] || fail "launcherLook not persisted"

# A bundled font whose file is missing falls back to Iosevka, not to a proportional font.
HAIRLINE_FONT_DIR=$PWD/.dev/no-fonts/ $D run
$D ipc settings setFont commit
sleep 1.5
[[ $($D ipc settings activeFamily) == "Iosevka Nerd Font" ]] || fail "missing font file → '$($D ipc settings activeFamily)'"
echo "PASS t1-settings"
