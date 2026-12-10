#!/usr/bin/env bash
# Dev harness: a nested Hyprland on workspace 10 of the live session, with monoline running inside it.
# Never touches the live shell. Every process is tracked by PID/PGID in .dev/.
#   start            start the nested compositor (no-op if running)
#   run [--dbus]     (re)start monoline inside it; --dbus gives it a private session bus
#   shot FILE        screenshot the nested output
#   pointer CMD …    move, click or drag a virtual pointer there (tests/vpointer.py)
#   env              print the nested env (eval it to run clients inside)
#   ipc ARGS...      qs ipc call ARGS against the dev instance
#   dbus CMD...      run CMD on the private bus of a `run --dbus` instance
#   type ARGS...     wtype ARGS into the nested compositor
#   log              print the dev instance log
#   stop             stop monoline and the nested compositor
set -euo pipefail
shopt -s extglob
ROOT=$(cd "$(dirname "$0")/.." && pwd)
DEV=$ROOT/.dev
mkdir -p "$DEV"
RT=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
export MONOLINE_CONFIG_DIR=${MONOLINE_CONFIG_DIR:-$DEV/config}
export MONOLINE_STATE_DIR=${MONOLINE_STATE_DIR:-$DEV/state}
# The shell imports cliphist's history once: never the live one (tests print result rows when they fail).
export CLIPHIST_DB_PATH=${CLIPHIST_DB_PATH:-$DEV/clip/db}
export MONOLINE_CACHE_DIR=${MONOLINE_CACHE_DIR:-$DEV/cache}
# The shell answers on its `debug` IPC target only with this set.
export MONOLINE_DEBUG=${MONOLINE_DEBUG:-1}
mkdir -p "$(dirname "$CLIPHIST_DB_PATH")"

nested_alive() { [[ -f $DEV/nested.pid ]] && kill -0 "$(cat "$DEV/nested.pid")" 2> /dev/null; }
load_env() { # shellcheck disable=SC1091
  source "$DEV/nested.env"
  export WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE
}

start() {
  nested_alive && return 0
  cat > "$DEV/nested.lua" << 'EOF'
hl.monitor({ output = "", mode = "2560x1440", position = "auto", scale = 1 })
hl.config({ misc = { disable_hyprland_logo = true, disable_splash_rendering = true },
            general = { gaps_out = 10, gaps_in = 5, border_size = 2 }, decoration = { rounding = 0 } })
-- The nested window sits on a hidden workspace and gets no frame callbacks, so tests draw on a headless output.
hl.monitor({ output = "ML-TEST", mode = "2560x1440@165", position = "3000x0", scale = 1 })
for i = 1, 5 do hl.workspace_rule({ workspace = tostring(i), monitor = "ML-TEST", persistent = true, default = i == 1 or nil }) end
EOF
  local before
  before=$(/usr/bin/ls "$RT/hypr")
  hyprctl dispatch "hl.exec_cmd('Hyprland -c $DEV/nested.lua > $DEV/nested.log 2>&1', { workspace = '10 silent' })" > /dev/null 2>&1 || true
  local sig=""
  for _ in $(seq 1 50); do
    sig=$(comm -13 <(echo "$before" | sort) <(/usr/bin/ls "$RT/hypr" | sort) | head -1)
    [[ -n $sig && -S $RT/hypr/$sig/.socket.sock ]] && break
    sleep 0.2
  done
  [[ -n $sig ]] || {
    echo "nested Hyprland did not start" >&2
    exit 1
  }
  local wl="" pid=""
  for _ in $( # the instance is listed a moment after its socket appears
    seq 1 50
  ); do
    read -r pid wl < <(hyprctl -j instances | jq -r --arg s "$sig" '.[] | select(.instance==$s) | "\(.pid) \(.wl_socket)"') || true
    [[ -n $wl ]] && break
    sleep 0.1
  done
  [[ -n $wl ]] || {
    echo "nested Hyprland has no wayland socket" >&2
    exit 1
  }
  printf 'WAYLAND_DISPLAY=%s\nHYPRLAND_INSTANCE_SIGNATURE=%s\n' "$wl" "$sig" > "$DEV/nested.env"
  echo "$pid" > "$DEV/nested.pid"
  HYPRLAND_INSTANCE_SIGNATURE=$sig hyprctl output create headless ML-TEST > /dev/null
  sleep 0.5
  # Turn off the nested window's own output so every surface (popups follow focus) lands on ML-TEST.
  local out
  out=$(HYPRLAND_INSTANCE_SIGNATURE=$sig hyprctl monitors -j | jq -r '.[] | select(.name != "ML-TEST") | .name')
  [[ -n $out ]] && HYPRLAND_INSTANCE_SIGNATURE=$sig hyprctl dispatch "function() hl.monitor({ output = \"$out\", disabled = true }) end" > /dev/null
  echo "nested: $wl $sig pid $pid"
}

stop_qs() {
  if [[ -f $DEV/qs.pgid ]]; then
    kill -- -"$(cat "$DEV/qs.pgid")" 2> /dev/null || true
    rm -f "$DEV/qs.pgid"
    sleep 0.3
  fi
}

run() {
  start
  load_env
  stop_qs
  # A live monoline may be running too. noctalia-qs refuses a second instance unless told; upstream allows it.
  local cmd=("$ROOT/bin/monoline")
  grep -q -- --allow-duplicate <<< "$(qs --help 2>&1)" && cmd+=(--allow-duplicate)
  # Without a private bus the notification server stays off, so the live shell keeps org.freedesktop.Notifications.
  if [[ ${1:-} == --dbus ]]; then
    cmd=(dbus-run-session -- "${cmd[@]}")
    unset MONOLINE_NO_NOTIFS
  else export MONOLINE_NO_NOTIFS=1; fi
  setsid "${cmd[@]}" > "$DEV/qs.log" 2>&1 &
  echo $! > "$DEV/qs.pgid"
  for _ in $(seq 1 50); do
    grep -q 'Configuration Loaded' "$DEV/qs.log" 2> /dev/null && break
    sleep 0.1
  done
  grep -q 'Configuration Loaded' "$DEV/qs.log" || {
    echo "monoline did not load:" >&2
    tail -20 "$DEV/qs.log" >&2
    exit 1
  }
  # Popups follow the focused monitor; tests screenshot ML-TEST.
  hyprctl dispatch 'hl.dsp.focus({ monitor = "ML-TEST" })' > /dev/null 2>&1 || true
}

case ${1:-} in
  start) start ;;
  run)
    shift
    run "$@"
    ;;
  shot)
    load_env
    timeout 10 grim -o ML-TEST "${2:?file}"
    ;;
  env)
    cat "$DEV/nested.env"
    echo "MONOLINE_CONFIG_DIR=$MONOLINE_CONFIG_DIR"
    echo "MONOLINE_STATE_DIR=$MONOLINE_STATE_DIR"
    echo "MONOLINE_CACHE_DIR=$MONOLINE_CACHE_DIR"
    echo "CLIPHIST_DB_PATH=$CLIPHIST_DB_PATH"
    ;;
  ipc)
    shift
    load_env # by pid: a live monoline may be running the same config
    # Test introspection lives on the `debug` target; tests call it by the target it inspects.
    case "$1 ${2:-}" in
      "launcher "@(settled|isOpen|query|results|selected|scroll|listY|actionsOpen|previewFits|perf|perfReset|previewRows|previewText|previewImage|actionTitles|actionTitle|mode|look|openMs)) set -- debug "${@:2}" ;;
      "osd visible") set -- debug osdVisible "${@:3}" ;;
      "osd text") set -- debug osdText "${@:3}" ;;
      "lock state") set -- debug lockState ;;
      "polkit fake") set -- debug polkitFake ;;
      "polkit state") set -- debug polkitState ;;
      "osd barStep" | "notifications "@(toasts|toastsVisible|invokeToast|historyOpen) | "privacy "* | "bar "@(segments|segment|volText|titleText|layout|tray|calendar|calendarShift|sys|perMonitor)) set -- debug "${@:2}" ;;
    esac
    timeout 5 qs ipc --pid "$(pgrep -g "$(cat "$DEV/qs.pgid")" -x 'qs|quickshell')" call "$@"
    ;;
  log) cat "$DEV/qs.log" ;;
  type)
    shift
    load_env
    wtype "$@"
    ;; # keys go to the nested compositor only
  pointer)
    shift
    load_env
    python3 "$(dirname "$0")/../tests/vpointer.py" "$@"
    ;; # a virtual pointer on the nested compositor only
  dbus)
    shift # run a command on the private bus of a `run --dbus` instance
    qpid=$(pgrep -g "$(cat "$DEV/qs.pgid")" -x 'qs|quickshell')
    DBUS_SESSION_BUS_ADDRESS=$(tr '\0' '\n' < "/proc/$qpid/environ" | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p') "$@"
    ;;
  stop)
    stop_qs
    if nested_alive; then
      load_env
      hyprctl dispatch 'hl.dsp.exit()' > /dev/null 2>&1 || true
    fi
    rm -f "$DEV/nested.pid"
    ;;
  *)
    sed -n '2,12p' "$0"
    exit 2
    ;;
esac
