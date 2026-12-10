#!/usr/bin/env bash
# Per-segment options: the cpu/mem segment can add gpu, temperature, swap and network, and drop either
# graph. Set from the segment's actions in the launcher's bar menu, or with setSegmentOption.
set -euo pipefail
cd "$(dirname "$0")/.."
source tests/lib.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t20-config MONOLINE_STATE_DIR=$PWD/.dev/t20-state

rm -rf "$MONOLINE_CONFIG_DIR" "$MONOLINE_STATE_DIR"
$D run
sleep 3
text() { $D ipc debug sysText; }
opts() { jq -c '.segmentOptions.sys // {}' "$MONOLINE_CONFIG_DIR/settings.json"; }

# Default: cpu with its graph, then mem, as before.
waitfor '[[ $(text) =~ ^cpu\ [▁▂▃▄▅▆▇█]+\ +[0-9]+%\ +mem\ [0-9]+%$ ]]' "default sys text: '$(text)'"

# The segment's actions in the bar menu list its options; one toggles the cpu graph off.
L search "bar sys"
waitfor '[[ $(L results | head -1) == sys ]]' "bar menu lacks sys: $(L results)"
for a in "cpu graph: on" "mem: on" "gpu: off" "temp: off" "swap: off" "net: off"; do
  grep -qxF "$a" <<< "$($D ipc debug actionTitles)" || fail "sys actions lack '$a': $($D ipc debug actionTitles)"
done
$D type -M ctrl l -m ctrl
waitfor '[[ $($D ipc debug actionsOpen) == true ]]' "actions did not open"
for _ in $(seq 1 12); do
  [[ $($D ipc debug actionTitle) == "cpu graph: on" ]] && break
  $D type -M ctrl j -m ctrl
done
[[ $($D ipc debug actionTitle) == "cpu graph: on" ]] || fail "couldn't select the cpu graph action"
$D type -k Return
waitfor '[[ $(opts) == "{\"cpuGraph\":false}" ]]' "cpu graph not switched off: $(opts)"
waitfor '[[ $(text) =~ ^cpu\ +[0-9]+% ]]' "cpu graph still shown: '$(text)'"
L close

# The rest through settings: each extra shows with its label once sampled.
for o in gpu temp swap net memGraph; do $D ipc settings setSegmentOption sys "$o" true > /dev/null; done
waitfor '[[ $(text) == *"gpu "*%* || ! -e /sys/class/drm/card0/device/gpu_busy_percent && ! -e /sys/class/drm/card1/device/gpu_busy_percent ]]' "gpu missing: '$(text)'"
waitfor '[[ $(text) == *"swap "*%* ]] || ! grep -q "^SwapTotal: *[1-9]" /proc/meminfo' "swap missing: '$(text)'"
waitfor '[[ $(text) == *"↓"*"↑"* ]]' "net missing: '$(text)'"
waitfor '[[ $(text) =~ mem\ [▁▂▃▄▅▆▇█]+ ]]' "mem graph missing: '$(text)'"
[[ $($D ipc settings setSegmentOption sys nope true) == false ]] || fail "unknown option accepted"
[[ $($D ipc settings setSegmentOption clock gpu true) == false ]] || fail "option on a segment without options accepted"

# Back to the default drops the stored options.
for o in gpu temp swap net memGraph; do $D ipc settings setSegmentOption sys "$o" false > /dev/null; done
$D ipc settings setSegmentOption sys cpuGraph true > /dev/null
waitfor '[[ $(opts) == "{}" ]]' "defaults still stored: $(opts)"
echo "PASS t20"
