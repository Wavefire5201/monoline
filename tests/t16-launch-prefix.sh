#!/usr/bin/env bash
# Task 16: with launchPrefix set (["app2unit", "--"], ["uwsm", "app", "--"]), apps and their actions
# start as `PREFIX entry.desktop[:action]` instead of running Exec. Uses a recorder as the prefix.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t16-config MONOLINE_STATE_DIR=$PWD/.dev/t16-state
fail() {
  echo "FAIL: $*"
  exit 1
}
L() { $D ipc launcher "$@"; }
waitfor() {
  local cond=$1 msg=$2
  for _ in $(seq 1 40); do
    eval "$cond" && return 0
    sleep 0.25
  done
  fail "$msg"
}

data=$PWD/.dev/t16-data rec=$PWD/.dev/t16-launches
rm -rf "$data" "$MONOLINE_CONFIG_DIR" "$MONOLINE_STATE_DIR" "$rec" .dev/t16-exec
mkdir -p "$data/applications" "$MONOLINE_CONFIG_DIR"
printf '%s\n' '[Desktop Entry]' 'Type=Application' 'Name=Monoline Test App' "Exec=touch $PWD/.dev/t16-exec" \
  'Actions=extra;' '' '[Desktop Action extra]' 'Name=Extra Window' "Exec=touch $PWD/.dev/t16-exec" \
  > "$data/applications/monoline-test.desktop"
printf '#!/bin/sh\necho "$*" >> %s\n' "$rec" > .dev/t16-recorder
chmod +x .dev/t16-recorder
printf '{"launchPrefix": ["%s", "--"]}\n' "$PWD/.dev/t16-recorder" > "$MONOLINE_CONFIG_DIR/settings.json"
export XDG_DATA_DIRS=$data:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}

$D run
L toggle
$D type 'monoline test'
waitfor '[[ $(L results | head -1) == "Monoline Test App" ]]' "test app not found"
$D type -k Return
waitfor '[[ -s $rec ]]' "Enter did not go through the prefix"
[[ $(head -1 "$rec") == "-- monoline-test.desktop" ]] || fail "prefix got '$(head -1 "$rec")'"

L toggle
$D type 'monoline test'
waitfor '[[ $(L results | head -1) == "Monoline Test App" && $(L settled) == true ]]' "test app not found again"
$D type -M ctrl l -m ctrl
waitfor '[[ $(L actionTitles) == *"extra window"* ]]' "actions lack the desktop action: $(L actionTitles)"
for _ in $(seq 1 5); do
  [[ $(L actionTitle) == "extra window" ]] && break
  $D type -k Down
  sleep 0.1
done
$D type -k Return
waitfor '[[ $(wc -l < "$rec") -ge 2 ]]' "the action did not go through the prefix"
[[ $(sed -n 2p "$rec") == "-- monoline-test.desktop:extra" ]] || fail "action prefix got '$(sed -n 2p "$rec")'"
[[ ! -e .dev/t16-exec ]] || fail "Exec ran despite the prefix"
echo "PASS t16"
