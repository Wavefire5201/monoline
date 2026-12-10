#!/usr/bin/env bash
# Task 14: the `debug` IPC target (launcher results, clipboard rows, window titles) answers only when
# MONOLINE_DEBUG=1, which dev-nested sets. Any other process of the user could otherwise read them.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t14-config MONOLINE_STATE_DIR=$PWD/.dev/t14-state
fail() {
  echo "FAIL: $*"
  exit 1
}

MONOLINE_DEBUG=0 $D run
[[ $($D ipc settings getFont) == Iosevka ]] || fail "settings target not answering"
# qs ipc exits 0 on an unknown target and says so on stdout.
out=$($D ipc launcher isOpen 2>&1 || true)
[[ $out == "Target not found."* ]] || fail "debug target answers without MONOLINE_DEBUG=1: $out"

$D run
[[ $($D ipc launcher isOpen) == false ]] || fail "debug target missing under dev-nested"
echo "PASS t14"
