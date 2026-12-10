#!/usr/bin/env bash
# Toasts, actions, timeouts, critical, DND, history cap and clear — on a private session bus.
set -euo pipefail
cd "$(dirname "$0")/.."
source tests/lib.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t4-config MONOLINE_STATE_DIR=$PWD/.dev/t4-state
n() { $D ipc notifications "$@"; }
toasts() { n toasts; }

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

# Toasts take no keyboard focus, so their actions are plain labels, not [key] hints.
# (notify-send waits while a notification with actions is open.)
$D dbus notify-send -t 0 -A r=reply labels "actions as words" > /dev/null &
waitfor '[[ $(toasts) == *labels* ]]' "labels toast never showed"
[[ $($D ipc debug toastActions) == "reply  dismiss" ]] || fail "toast actions: '$($D ipc debug toastActions)'"
n clear

# History keys: the newest card is selected and only it shows its [key] hints; j/k move; its action
# letters run its actions; d dismisses it.
hs() { $D ipc debug history; }
$D dbus notify-send -t 0 aaa "oldest"
$D dbus notify-send -t 0 -w -A r=reply bbb "middle" > "$out" &
ns=$!
waitfor '[[ $(n count) == 2 ]]' "second notification missing"
$D dbus notify-send -t 0 ccc "newest"
waitfor '[[ $(n count) == 3 ]]' "third notification missing"
n toggleHistory
waitfor '[[ $(hs | jq -c "[.sel, .hinted]") == "[0,[0]]" ]]' "history selection at open: $(hs)"
$D type j
waitfor '[[ $(hs | jq -c "[.sel, .hinted]") == "[1,[1]]" ]]' "j did not select the next card: $(hs)"
$D type r
wait $ns || true
[[ $(cat "$out") == r ]] || fail "r on the selected card printed '$(cat "$out")'"
waitfor '[[ $(n count) == 2 ]]' "acted-on card still in history: $(n count)"
$D type d
waitfor '[[ $(hs | jq -c .summaries) == '"'"'["ccc"]'"'"' ]]' "d dismissed the wrong card: $(hs)"
$D type k
waitfor '[[ $(hs | jq .sel) == 0 ]]' "k did not move up: $(hs)"

# Clear from the panel: the cards leave one after another, and the window keeps its size the whole
# time (it used to shrink in one jump and slide).
for i in 1 2 3; do $D dbus notify-send -t 0 "more $i" "x"; done
waitfor '[[ $(n count) == 4 ]]' "count before clear: $(n count)"
lh() { nested hyprctl layers -j | jq '[.. | objects | select(.namespace? == "monoline-history") | .h] | first'; }
h0=$(lh)
$D type c
[[ $(n count) -gt 0 ]] || fail "clear removed everything at once, with no animation"
waitfor '[[ $(n count) == 0 ]]' "clear left $(n count)"
[[ $(lh) == "$h0" ]] || fail "history window changed height on clear: $h0 → $(lh)"
n toggleHistory

# Cap at 50, then clear.
for i in $(seq 1 52); do $D dbus notify-send -t 1 "bulk $i" "x"; done
waitfor '[[ $(n count) == 50 ]]' "history not capped at 50 (count $(n count))"
n clear
[[ $(n count) == 0 ]] || fail "clear left $(n count)"
errors
echo "PASS t4-notifs"
