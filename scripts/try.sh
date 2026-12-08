#!/usr/bin/env bash
# Try hairline on the live desktop in place of noctalia, then go back. Hyprland config is untouched.
#   scripts/try.sh on    stop noctalia; start hairline and the cliphist watchers; bind Super+Space/V/./N
#   scripts/try.sh restart  restart hairline (picks up startup settings such as the render loop); rebind
#   scripts/try.sh off   stop hairline; reload Hyprland (drops the temporary binds); start noctalia
#   scripts/try.sh binds add the temporary binds if a config reload dropped them (hairline runs this itself
#                        on every reload while it runs under try.sh: HAIRLINE_TRIAL=1)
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
# Temporary binds to hairline's global shortcuts (no process per keypress). Hyprland drops them on any
# config reload, and adding twice doubles them, so add only while Super+Space has just the config's bind.
bind_ours() {
  local n; n=$(hyprctl binds -j | jq '[.[] | select(.key == "space" and .modmask == 64)] | length')
  (( n < 2 )) || return 0
  hyprctl eval "
    hl.bind('SUPER + space', hl.dsp.global('hairline:launcher'))
    hl.bind('SUPER + V', hl.dsp.global('hairline:clipboard'))
    hl.bind('SUPER + period', hl.dsp.global('hairline:emoji'))
    hl.bind('SUPER + N', hl.dsp.global('hairline:history'))" >/dev/null
}
start_hairline() {
  hl_exec "sh -c 'HAIRLINE_TRIAL=1 exec $ROOT/scripts/run.sh --allow-duplicate >$STATE/qs.log 2>&1'"
  for _ in $(seq 1 30); do [[ -n $(hairline) ]] && break; sleep 0.2; done
  [[ -n $(hairline) ]] || { echo "hairline did not start; see $STATE/qs.log"; exit 1; }
  bind_ours
}
# --allow-duplicate: a nested test instance of the same config would otherwise block the live one.
hairline() { live_qs -p "$ROOT" --allow-duplicate; live_qs -p "$ROOT"; }
# Clipboard watchers, plain (`cliphist store`, noctalia's) or through scripts/clip-store (copy metadata).
watchers() { pgrep -f 'wl-paste --type (text|image) --watc[h]' || true; }
hooked() { pgrep -f 'wl-paste --type (text|image) --watch .*clip-stor[e]' || true; }
ensure_watchers() {
  [[ $(hooked | wc -l) -ge 2 ]] && return 0
  stop_pids $(watchers)
  hl_exec "wl-paste --type text --watch $ROOT/scripts/clip-store"
  hl_exec "wl-paste --type image --watch $ROOT/scripts/clip-store"
  sleep 0.3; watchers > "$STATE/watchers.pids"
}

case ${1:-} in
  on)
    [[ -z $(hairline) ]] || { bind_ours; ensure_watchers; echo "hairline already running (binds and watchers checked)"; exit 0; }
    stop_pids $(live_qs -c noctalia-shell)
    sleep 0.5
    # noctalia ran the cliphist watchers as its children; hairline doesn't, so run them here.
    ensure_watchers
    start_hairline
    echo "hairline on (pid $(hairline)). Back to noctalia: scripts/try.sh off"
    ;;
  restart)
    [[ -n $(hairline) ]] || { echo "hairline is not running; use: scripts/try.sh on"; exit 1; }
    stop_pids $(hairline)
    start_hairline
    ensure_watchers
    echo "hairline restarted (pid $(hairline))"
    ;;
  off)
    stop_pids $(hairline)
    # noctalia starts its own watchers; ours (or ones orphaned when noctalia stopped) would double up.
    [[ -n $(live_qs -c noctalia-shell) ]] || stop_pids $(watchers)
    rm -f "$STATE/watchers.pids"
    hyprctl reload >/dev/null
    [[ -n $(live_qs -c noctalia-shell) ]] || hl_exec "qs -c noctalia-shell"
    for _ in $(seq 1 30); do [[ -n $(live_qs -c noctalia-shell) ]] && break; sleep 0.2; done
    [[ -n $(live_qs -c noctalia-shell) ]] && echo "noctalia back" || { echo "noctalia did not start"; exit 1; }
    ;;
  binds)
    # A reload clears and re-adds the config's binds a moment after its event: keep ours present for 5 s
    # (bind_ours adds only while Super+Space has fewer than two binds, so this never doubles them).
    for _ in $(seq 1 10); do sleep 0.5; bind_ours; done ;;
  *) sed -n '2,7p' "$0"; exit 2 ;;
esac
