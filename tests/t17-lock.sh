#!/usr/bin/env bash
# Task 17: the opt-in lock screen (lockScreen) locks over IPC, keeps the session locked on a wrong
# password and unlocks on a right one (PAM against a test stack: pam_deny, then pam_permit), and
# idleLockMinutes / idleOffMinutes lock and blank the screen after idle. Never reaches loginctl.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t17-config MONOLINE_STATE_DIR=$PWD/.dev/t17-state
export MONOLINE_PAM_DIR=$PWD/.dev/t17-pam
fail() {
  echo "FAIL: $*"
  exit 1
}
waitfor() {
  local cond=$1 msg=$2 n=${3:-40}
  for _ in $(seq 1 "$n"); do
    eval "$cond" && return 0
    sleep 0.25
  done
  fail "$msg"
}
state() { $D ipc lock state | jq -r ".$1"; }
nested() { (
  set -a
  source .dev/nested.env
  "$@"
); }
dpms() { nested hyprctl monitors -j | jq -r '.[0].dpmsStatus'; }
pam() { printf 'auth required %s\n' "$1" > "$MONOLINE_PAM_DIR/login"; }
settings() { printf '%s\n' "$1" > "$MONOLINE_CONFIG_DIR/settings.json"; }

restore() { nested hyprctl eval "hl.config({ misc = { allow_session_lock_restore = $1 } })" > /dev/null; }
# Leave no instance that locks itself when idle: restarting a locked shell strands Hyprland's lock.
cleanup() {
  settings '{"lockScreen": true}'
  pam pam_permit.so
  if [[ $(state locked 2> /dev/null) == true ]]; then
    $D type x
    $D type -k Return
  fi
  restore false
  nested hyprctl dispatch 'hl.dsp.dpms({ action = "enable" })' > /dev/null
}
trap cleanup EXIT

rm -rf "$MONOLINE_CONFIG_DIR" "$MONOLINE_STATE_DIR" "$MONOLINE_PAM_DIR"
mkdir -p "$MONOLINE_CONFIG_DIR" "$MONOLINE_PAM_DIR"
pam pam_deny.so

# Screen off after idle, back on with input. No idle lock here.
settings '{"lockScreen": true, "idleOffMinutes": 0.05}'
$D run
nested hyprctl dispatch 'hl.dsp.dpms({ action = "enable" })' > /dev/null
waitfor '[[ $(dpms) == false ]]' "screen not off after 3 s idle (dpms $(dpms))" 40
$D type -k space # a bare modifier does not count as activity
waitfor '[[ $(dpms) == true ]]' "screen not back on after input"

# Lock over IPC; a wrong password keeps it locked.
settings '{"lockScreen": true}'
$D run
[[ $(state locked) == false ]] || fail "locked at startup"
$D ipc lock lock
waitfor '[[ $(state locked) == true && $(state secure) == true ]]' "lock did not engage: $($D ipc lock state)"
$D type wrong
$D type -k Return
waitfor '[[ $(state failed) == true ]]' "wrong password not reported: $($D ipc lock state)"
[[ $(state locked) == true ]] || fail "unlocked on a wrong password"
[[ $(state typed) == 0 ]] || fail "the field kept the wrong password"

# The right one (pam_permit takes anything) unlocks.
pam pam_permit.so
$D type right
$D type -k Return
waitfor '[[ $(state locked) == false ]]' "did not unlock: $($D ipc lock state)"

# Locks itself after idle.
settings '{"lockScreen": true, "idleLockMinutes": 0.05}'
$D run
waitfor '[[ $(state locked) == true ]]' "did not lock after 3 s idle" 40
$D type x
$D type -k Return
waitfor '[[ $(state locked) == false ]]' "did not unlock after the idle lock"

# A shell restarted while locked can take the lock back (with misc.allow_session_lock_restore).
settings '{"lockScreen": true}'
restore true
$D ipc lock lock
waitfor '[[ $(state locked) == true ]]' "did not lock before the restart"
$D run
[[ $(state locked) == false ]] || fail "restarted shell starts locked"
$D ipc lock lock
waitfor '[[ $(state locked) == true && $(state secure) == true ]]' "restarted shell could not retake the lock"
$D type x
$D type -k Return
waitfor '[[ $(state locked) == false ]]' "did not unlock the retaken lock"
echo "PASS t17"
