#!/usr/bin/env bash
# scripts/paste-to sends the paste shortcut only to the window the launcher opened over, once it has
# focus again; to no other window. Uses a fake hyprctl.
set -euo pipefail
cd "$(dirname "$0")/.."
fail() {
  echo "FAIL: $*"
  exit 1
}
export FAKE_HYPR PATH=$PWD/tests/fixtures/hypr-bin:$PATH
win() { printf '{"address":"%s","class":"%s"}\n' "$1" "$2"; }
# case NAME TARGET ACTIVE-LINES... : run paste-to against a sequence of activewindow answers.
case_() {
  local name=$1 target=$2
  shift 2
  FAKE_HYPR=$(mktemp -d)
  printf '%s\n' "$@" > "$FAKE_HYPR/active"
  timeout 3 scripts/paste-to "$target" || fail "$name: exit $?"
  sent=$(cat "$FAKE_HYPR/dispatch" 2> /dev/null || true)
  rm -rf "$FAKE_HYPR"
}

case_ "terminal" 0xaa "$(win 0xaa kitty)"
[[ $sent == *'mods = "CTRL SHIFT", key = "V"'* ]] || fail "terminal: sent '$sent'"
case_ "app" 0xaa "$(win 0xaa firefox)"
[[ $sent == *'mods = "CTRL", key = "V"'* ]] || fail "app: sent '$sent'"
case_ "address without 0x" aa "$(win 0xaa firefox)"
[[ -n $sent ]] || fail "address without 0x: nothing sent"
case_ "focus returns late" 0xaa "" "" "" "$(win 0xaa firefox)"
[[ -n $sent ]] || fail "focus returns late: nothing sent"
case_ "another window" 0xaa "$(win 0xbb kitty)"
[[ -z $sent ]] || fail "another window: sent '$sent'"
case_ "another window after none" 0xaa "" "$(win 0xbb kitty)" "$(win 0xaa kitty)"
[[ -z $sent ]] || fail "another window after none: sent '$sent'"
case_ "never focused" 0xaa ""
[[ -z $sent ]] || fail "never focused: sent '$sent'"
case_ "no target" "" "$(win 0xaa kitty)"
[[ -z $sent ]] || fail "no target: sent '$sent'"
echo "paste-to.test: all passed"
