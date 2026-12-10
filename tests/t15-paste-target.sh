#!/usr/bin/env bash
# Task 15: Enter pastes only into the window the launcher opened over. If that window closed while the
# launcher was up, focus falls to another one; the entry is then copied but not pasted there.
# scripts/paste-to's rules are unit-tested in paste-to.test.sh; this checks the wiring.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t15-config MONOLINE_STATE_DIR=$PWD/.dev/t15-state MONOLINE_CACHE_DIR=$PWD/.dev/t15-cache
export CLIPHIST_DB_PATH=$PWD/.dev/t15-clip/db
fail() {
  echo "FAIL: $*"
  exit 1
}
L() { $D ipc launcher "$@"; }
waitfor() {
  local cond=$1 msg=$2 n=${3:-40}
  for _ in $(seq 1 "$n"); do
    eval "$cond" && return 0
    sleep 0.25
  done
  fail "$msg"
}
nested() { (
  set -a
  source .dev/nested.env
  "$@"
); }
paste() { (
  source .dev/nested.env
  WAYLAND_DISPLAY=$WAYLAND_DISPLAY timeout 3 wl-paste --no-newline 2> /dev/null
) || true; }
# A raw-mode terminal that writes whatever is pasted into it (up to 5 bytes) to .dev/t15-CLASS.txt.
reader() {
  rm -f ".dev/t15-$1.txt"
  nested setsid kitty --class "$1" -e sh -c "stty raw -echo; head -c 5 > $PWD/.dev/t15-$1.txt" > /dev/null 2>&1 &
  waitfor '[[ $(nested hyprctl activewindow -j | jq -r .class) == '"$1"' ]]' "$1 did not get focus"
}
cleanup() {
  for c in t15-under t15-other; do
    pid=$(nested hyprctl clients -j | jq -r ".[] | select(.class == \"$c\") | .pid")
    [[ -n $pid ]] && kill "$pid" 2> /dev/null || true
  done
}
trap 'cleanup; nested hyprctl dispatch "hl.dsp.focus({ workspace = 1 })" > /dev/null' EXIT

rm -rf .dev/t15-clip "$MONOLINE_CACHE_DIR" "$MONOLINE_STATE_DIR"
mkdir -p .dev/t15-clip
$D run
nested hyprctl dispatch 'hl.dsp.focus({ workspace = 7 })' > /dev/null # an empty one: focus falls back to t15-other
reader t15-other
reader t15-under
printf 'probe' | cliphist store
L open clip
waitfor '[[ $(L results | head -1) == "probe" && $(L settled) == true ]]' "probe not on top"
kill "$(nested hyprctl clients -j | jq -r '.[] | select(.class == "t15-under") | .pid')"
waitfor '[[ -z $(nested hyprctl clients -j | jq -r ".[] | select(.class == \"t15-under\") | .pid") ]]' "t15-under did not close"
$D type -k Return
waitfor '[[ $(paste) == "probe" ]]' "Enter did not copy the entry: '$(paste)'" 8
waitfor '[[ $(nested hyprctl activewindow -j | jq -r .class) == t15-other ]]' "focus did not fall back to t15-other: $(nested hyprctl activewindow -j | jq -r .class)"
sleep 2 # past the time the paste waits for its window
[[ ! -s .dev/t15-t15-other.txt ]] || fail "pasted into the window focus fell back to: '$(cat .dev/t15-t15-other.txt)'"
echo "PASS t15"
