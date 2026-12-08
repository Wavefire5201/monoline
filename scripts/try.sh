#!/usr/bin/env bash
# Try hairline on the live desktop in place of noctalia, then go back. Hyprland config is untouched.
#   scripts/try.sh on    stop noctalia; start hairline and the cliphist watchers; bind Super+Space/V/./N
#   scripts/try.sh off   stop hairline; reload Hyprland (drops the temporary binds); start noctalia
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
STATE=$ROOT/.dev/try
mkdir -p "$STATE"
: "${WAYLAND_DISPLAY:?run from the live session}"

# qs pids whose argv is exactly "$*" on this display (never a nested test instance).
live_qs() {
  local p
  for p in $(pgrep -x qs || true); do
    [[ $(tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null) == "qs $* " ]] || continue
    # no grep -q: it exits early, tr gets SIGPIPE and pipefail fails the test
    [[ $'\n'$(tr '\0' '\n' < "/proc/$p/environ" 2>/dev/null)$'\n' == *$'\n'"WAYLAND_DISPLAY=$WAYLAND_DISPLAY"$'\n'* ]] && echo "$p"
  done
}
stop_pids() {
  [[ -n $* ]] || return 0
  kill "$@" 2>/dev/null || true
  for _ in $(seq 1 20); do kill -0 "$@" 2>/dev/null || return 0; sleep 0.1; done
  kill -9 "$@" 2>/dev/null || true
}
# Start through Hyprland so the process gets the session env and outlives this shell.
hl_exec() { hyprctl dispatch "hl.dsp.exec_cmd(\"$1\")" >/dev/null; }
watchers() { pgrep -f 'wl-paste --type (text|image) --watch cliphist stor[e]' || true; }

case ${1:-} in
  on)
    [[ -z $(live_qs -p "$ROOT") ]] || { echo "hairline already running"; exit 0; }
    stop_pids $(live_qs -c noctalia-shell)
    sleep 0.5
    # noctalia ran the cliphist watchers as its children; hairline doesn't, so run them here.
    if [[ -z $(watchers) ]]; then
      hl_exec "wl-paste --type text --watch cliphist store"
      hl_exec "wl-paste --type image --watch cliphist store"
      sleep 0.3; watchers > "$STATE/watchers.pids"
    fi
    hl_exec "sh -c 'exec qs -p $ROOT >$STATE/qs.log 2>&1'"
    ipc="qs -p $ROOT ipc call"
    hyprctl eval "
      hl.bind('SUPER + space', hl.dsp.exec_cmd('$ipc launcher toggle'))
      hl.bind('SUPER + V', hl.dsp.exec_cmd('$ipc launcher open clip'))
      hl.bind('SUPER + period', hl.dsp.exec_cmd('$ipc launcher open emoji'))
      hl.bind('SUPER + N', hl.dsp.exec_cmd('$ipc notifications toggleHistory'))" >/dev/null
    for _ in $(seq 1 30); do [[ -n $(live_qs -p "$ROOT") ]] && break; sleep 0.2; done
    [[ -n $(live_qs -p "$ROOT") ]] || { echo "hairline did not start; see $STATE/qs.log"; exit 1; }
    echo "hairline on (pid $(live_qs -p "$ROOT")). Back to noctalia: scripts/try.sh off"
    ;;
  off)
    stop_pids $(live_qs -p "$ROOT")
    # noctalia starts its own watchers; ours (or ones orphaned when noctalia stopped) would double up.
    [[ -n $(live_qs -c noctalia-shell) ]] || stop_pids $(watchers)
    rm -f "$STATE/watchers.pids"
    hyprctl reload >/dev/null
    [[ -n $(live_qs -c noctalia-shell) ]] || hl_exec "qs -c noctalia-shell"
    for _ in $(seq 1 30); do [[ -n $(live_qs -c noctalia-shell) ]] && break; sleep 0.2; done
    [[ -n $(live_qs -c noctalia-shell) ]] && echo "noctalia back" || { echo "noctalia did not start"; exit 1; }
    ;;
  *) sed -n '2,4p' "$0"; exit 2 ;;
esac
