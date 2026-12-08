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

$D ipc settings setLauncherLook palette
sleep 0.5
[[ $(jq -r .launcherLook "$HAIRLINE_CONFIG_DIR/settings.json") == palette ]] || fail "launcherLook not persisted"
echo "PASS t1-settings"
