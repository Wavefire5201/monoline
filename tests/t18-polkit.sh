#!/usr/bin/env bash
# Task 18: the opt-in polkit dialog (polkitAgent). Polkit takes one agent per session and the nested
# shell shares the real one, so this drives the dialog with a stand-in request
# (tests/fixtures/FakeAuthFlow.qml): a wrong password keeps it open, the right one closes it, Esc cancels.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t18-config MONOLINE_STATE_DIR=$PWD/.dev/t18-state
fail() {
  echo "FAIL: $*"
  exit 1
}
waitfor() {
  local cond=$1 msg=$2
  for _ in $(seq 1 40); do
    eval "$cond" && return 0
    sleep 0.25
  done
  fail "$msg"
}
st() { $D ipc polkit state | jq -r ".$1"; }
rm -rf "$MONOLINE_CONFIG_DIR" "$MONOLINE_STATE_DIR"
mkdir -p "$MONOLINE_CONFIG_DIR"

# Off by default: no agent, no dialog.
$D run
[[ $($D ipc polkit fake) == "polkitAgent is off" ]] || fail "agent loaded without polkitAgent"

printf '{"polkitAgent": true}\n' > "$MONOLINE_CONFIG_DIR/settings.json"
$D run
[[ $($D ipc polkit fake) == ok ]] || fail "could not open the stand-in request"
waitfor '[[ $(st open) == true ]]' "dialog did not open: $($D ipc polkit state)"
$D shot .dev/t18-dialog.png
$D type wrong
waitfor '[[ $(st typed) == 5 ]]' "typing did not reach the dialog"
$D type -k Return
waitfor '[[ $(st failed) == true ]]' "wrong password not reported"
[[ $(st open) == true ]] || fail "dialog closed on a wrong password"
[[ $(st typed) == 0 ]] || fail "the field kept the wrong password"
$D type right
$D type -k Return
waitfor '[[ $(st ok) == true && $(st open) == false ]]' "right password did not close it: $($D ipc polkit state)"
[[ $($D ipc polkit state | jq -c .tries) == '["wrong","right"]' ]] || fail "submitted $($D ipc polkit state | jq -c .tries)"

[[ $($D ipc polkit fake) == ok ]] || fail "could not open a second request"
waitfor '[[ $(st open) == true ]]' "second dialog did not open"
$D type -k Escape
waitfor '[[ $(st cancelled) == true && $(st open) == false ]]' "Esc did not cancel"
echo "PASS t18"
