#!/usr/bin/env bash
# Task 4: toasts, actions, timeouts, critical, DND, history cap and clear — on a private session bus.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t4-config MONOLINE_STATE_DIR=$PWD/.dev/t4-state
fail() {
  echo "FAIL: $*"; exit 1
}
n() { $D ipc notifications "$@"; }
toasts() { n toasts; }
waitfor() {
  local cond=$1 msg=$2
  for _ in $(seq 1 40); do
    eval "$cond" && return 0
    sleep 0.25
  done
  fail "$msg"
}
errors() { $D log | grep -E 'ReferenceError|TypeError|is not a type|Cannot assign|Unable to assign|is not defined' && fail "QML errors in log" || true; }

$D run --dbus
sleep 1
errors
[[ $(toasts) == '[]' ]] || fail "toasts at startup: $(toasts)"

# Toast + action: notify-send -w prints the invoked action key.
out=$PWD/.dev/t4-action.out
$D dbus notify-send -w -A r=reply maya "are you on tonight?" > "$out" &
ns=$!
waitfor '[[ $(toasts) == *maya* ]]' "toast for maya never showed"
$D shot .dev/t4-toast.png
[[ $(n invokeToast r) == true ]] || fail "invokeToast r returned false"
wait $ns || true
[[ $(cat "$out") == r ]] || fail "action not delivered, notify-send printed '$(cat "$out")'"
[[ $(toasts) == '[]' ]] || fail "toast still up after its action"
# A non-resident notification is handled once acted on, so it leaves history too.
[[ $(n count) == 0 ]] || fail "history count $(n count) after action, want 0"

# Timeout: -t 1000 leaves within ~1.5 s but stays in history. Critical ignores timeouts.
$D dbus notify-send -t 1000 quick "gone soon"
$D dbus notify-send -u critical -t 1000 crit "stays"
waitfor '[[ $(toasts) == *quick* ]]' "quick toast never showed"
sleep 2
[[ $(toasts) != *quick* ]] || fail "1 s toast still up after 2 s"
[[ $(toasts) == *crit* ]] || fail "critical toast timed out"
[[ $(n count) == 2 ]] || fail "history count $(n count), want 2"
n invokeToast d > /dev/null
[[ $(n count) == 1 ]] || fail "[d] did not dismiss the critical notification"

# Replacement (notify-send -r): an expired toast comes back with the new text; one still showing
# restarts its timer.
id=$($D dbus notify-send -p -t 1000 prog "step 1")
waitfor '[[ $(toasts) == *prog* ]]' "prog toast never showed"
sleep 2
[[ $(toasts) != *prog* ]] || fail "prog toast did not time out"
$D dbus notify-send -r "$id" -t 1500 prog2 "step 2"
waitfor '[[ $(toasts) == *prog2* ]]' "replaced notification did not show again: $(toasts)"
sleep 1
$D dbus notify-send -r "$id" -t 1500 prog3 "step 3"
sleep 1
[[ $(toasts) == *prog3* ]] || fail "replacing a visible toast did not restart its timer: $(toasts)"
[[ $(toasts) != *prog2*prog3* && $(toasts) != *prog3*prog3* ]] || fail "replacement duplicated the toast: $(toasts)"
sleep 1.5
[[ $(toasts) != *prog* ]] || fail "replaced toast never timed out"
[[ $(n count) == 2 ]] || fail "history count $(n count) after replacements, want 2 (one entry per id)"
$D dbus gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications \
  --method org.freedesktop.Notifications.CloseNotification "$id" > /dev/null
waitfor '[[ $(n count) == 1 ]]' "CloseNotification left count $(n count), want 1"

# DND: no toast, still recorded.
n toggleDnd
$D dbus notify-send quiet "shh"
sleep 1
[[ $(toasts) != *quiet* ]] || fail "toast shown under DND"
[[ $(n count) == 2 ]] || fail "DND notification not in history"
n toggleDnd

# History panel opens and closes; live toasts hide under it.
$D dbus notify-send -t 0 pinned "stays up"
waitfor '[[ $(n toastsVisible) == true ]]' "pinned toast not visible"
n toggleHistory
sleep 0.5
[[ $(n historyOpen) == true ]] || fail "history did not open"
[[ $(n toastsVisible) == false ]] || fail "toasts drawn under the open history"
$D shot .dev/t4-history.png
n toggleHistory
[[ $(n historyOpen) == false ]] || fail "history did not close"
[[ $(n toastsVisible) == true ]] || fail "toasts did not come back after history closed"

# Cap at 50, then clear.
for i in $(seq 1 52); do $D dbus notify-send -t 1 "bulk $i" "x"; done
waitfor '[[ $(n count) == 50 ]]' "history not capped at 50 (count $(n count))"
n clear
[[ $(n count) == 0 ]] || fail "clear left $(n count)"
errors
echo "PASS t4-notifs"
