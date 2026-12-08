#!/usr/bin/env bash
# Dev harness: a nested Hyprland on workspace 10 of the live session, with hairline running inside it.
# Never touches the live shell. Every process is tracked by PID/PGID in .dev/.
#   start            start the nested compositor (no-op if running)
#   run [--dbus]     (re)start hairline inside it; --dbus gives it a private session bus
#   shot FILE        screenshot the nested output
#   env              print the nested env (eval it to run clients inside)
#   ipc ARGS...      qs ipc call ARGS against the dev instance
#   stop             stop hairline and the nested compositor
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
DEV=$ROOT/.dev
mkdir -p "$DEV"
RT=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
export HAIRLINE_CONFIG_DIR=${HAIRLINE_CONFIG_DIR:-$DEV/config}
export HAIRLINE_STATE_DIR=${HAIRLINE_STATE_DIR:-$DEV/state}

nested_alive() { [[ -f $DEV/nested.pid ]] && kill -0 "$(cat "$DEV/nested.pid")" 2>/dev/null; }
load_env() { # shellcheck disable=SC1091
  source "$DEV/nested.env"; export WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE; }

start() {
  nested_alive && return 0
  cat > "$DEV/nested.lua" <<'EOF'
hl.monitor({ output = "", mode = "2560x1440", position = "auto", scale = 1 })
hl.config({ misc = { disable_hyprland_logo = true, disable_splash_rendering = true },
            general = { gaps_out = 10, gaps_in = 5, border_size = 2 }, decoration = { rounding = 0 } })
for i = 1, 5 do hl.workspace_rule({ workspace = tostring(i), persistent = true }) end
EOF
  local before; before=$(/usr/bin/ls "$RT/hypr")
  hyprctl dispatch "hl.exec_cmd('Hyprland -c $DEV/nested.lua > $DEV/nested.log 2>&1', { workspace = '10 silent' })" >/dev/null 2>&1 || true
  local sig="" i
  for i in $(seq 1 50); do
    sig=$(comm -13 <(echo "$before" | sort) <(/usr/bin/ls "$RT/hypr" | sort) | head -1)
    [[ -n $sig && -S $RT/hypr/$sig/.socket.sock ]] && break
    sleep 0.2
  done
  [[ -n $sig ]] || { echo "nested Hyprland did not start" >&2; exit 1; }
  local wl="" pid=""
  for i in $(seq 1 50); do # the instance is listed a moment after its socket appears
    read -r pid wl < <(hyprctl -j instances | jq -r --arg s "$sig" '.[] | select(.instance==$s) | "\(.pid) \(.wl_socket)"') || true
    [[ -n $wl ]] && break
    sleep 0.1
  done
  [[ -n $wl ]] || { echo "nested Hyprland has no wayland socket" >&2; exit 1; }
  printf 'WAYLAND_DISPLAY=%s\nHYPRLAND_INSTANCE_SIGNATURE=%s\n' "$wl" "$sig" > "$DEV/nested.env"
  echo "$pid" > "$DEV/nested.pid"
  echo "nested: $wl $sig pid $pid"
}

stop_qs() {
  if [[ -f $DEV/qs.pgid ]]; then kill -- -"$(cat "$DEV/qs.pgid")" 2>/dev/null || true; rm -f "$DEV/qs.pgid"; sleep 0.3; fi
}

run() {
  start; load_env; stop_qs
  local cmd=(qs -p "$ROOT")
  [[ ${1:-} == --dbus ]] && cmd=(dbus-run-session -- "${cmd[@]}")
  setsid "${cmd[@]}" > "$DEV/qs.log" 2>&1 &
  echo $! > "$DEV/qs.pgid"
  local i; for i in $(seq 1 50); do grep -q 'Configuration Loaded' "$DEV/qs.log" 2>/dev/null && break; sleep 0.1; done
  grep -q 'Configuration Loaded' "$DEV/qs.log" || { echo "hairline did not load:" >&2; tail -20 "$DEV/qs.log" >&2; exit 1; }
}

case ${1:-} in
  start) start ;;
  run) shift; run "$@" ;;
  shot) load_env; grim "${2:?file}" ;;
  env) cat "$DEV/nested.env"; echo "HAIRLINE_CONFIG_DIR=$HAIRLINE_CONFIG_DIR"; echo "HAIRLINE_STATE_DIR=$HAIRLINE_STATE_DIR" ;;
  ipc) shift; load_env; qs -p "$ROOT" ipc call "$@" ;;
  log) cat "$DEV/qs.log" ;;
  stop) stop_qs
        if nested_alive; then load_env; hyprctl dispatch 'hl.dsp.exit()' >/dev/null 2>&1 || true; fi
        rm -f "$DEV/nested.pid" ;;
  *) sed -n '2,10p' "$0"; exit 2 ;;
esac
