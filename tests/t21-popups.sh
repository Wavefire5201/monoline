#!/usr/bin/env bash
# One bar popup at a time, driven by a real (virtual) pointer: hover opens after a delay, moving onto
# another segment switches at once, a clicked popup or the calendar holds until closed, and the mic
# segment shows who records in a delayed popup instead of widening.
set -euo pipefail
cd "$(dirname "$0")/.."
source tests/lib.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t21-config MONOLINE_STATE_DIR=$PWD/.dev/t21-state

rm -rf "$MONOLINE_CONFIG_DIR" "$MONOLINE_STATE_DIR"
$D run
waitfor '[[ -f $MONOLINE_CONFIG_DIR/settings.json ]]' "no settings.json"
# The ai segment needs a collector; the fixture stands in for one.
jq --arg c "$PWD/tests/fixtures/fake-ai-collector.py" '.aiCollector = $c' "$MONOLINE_CONFIG_DIR/settings.json" > .dev/t21.json
mv .dev/t21.json "$MONOLINE_CONFIG_DIR/settings.json"
waitfor '[[ $($D ipc bar segment ai) == true ]]' "ai segment hidden"

by=1432 # on the bar
popup() { $D ipc debug popup; }
x() { $D ipc debug segX "$1"; }
away() { $D pointer move 1280 600; }
# Segments that find their data late (the ai collector, brightness's DDC probe) shift the rest: wait
# until sys stays put.
settled() {
  local a b
  for _ in $(seq 1 40); do
    a=$(x sys)
    sleep 0.5
    b=$(x sys)
    [[ $a == "$b" ]] && return 0
  done
  fail "the bar kept moving"
}
settled

# Hover: nothing at once, the popup after a short delay, gone a moment after leaving.
away
$D pointer move "$(x sys)" $by
[[ $(popup) == "" ]] || fail "sys popup opened with no delay"
waitfor '[[ $(popup) == sys ]]' "sys popup did not open on hover"
# Onto the neighbour: it switches at once, and the two never show together.
$D pointer hover "$(x sys)" $by "$(x ai)" $by 4
sleep 0.1
[[ $(popup) == ai ]] || fail "moving onto ai did not switch at once: '$(popup)'"
[[ $($D ipc debug sys | jq .open) == false && $($D ipc debug ai | jq .open) == true ]] ||
  fail "sys $($D ipc debug sys | jq .open), ai $($D ipc debug ai | jq .open) after the switch"
away
waitfor '[[ $(popup) == "" ]]' "ai popup stayed after the pointer left"

# A click pins sys: hovering ai leaves it alone; a second click closes it.
$D pointer click "$(x sys)" $by
waitfor '[[ $(popup) == sys ]]' "click did not pin sys"
$D pointer move "$(x ai)" $by
sleep 0.6
[[ $(popup) == sys ]] || fail "hovering ai replaced the pinned sys popup: '$(popup)'"
$D pointer click "$(x sys)" $by
waitfor '[[ $(popup) == "" ]]' "second click did not close sys"

# The calendar holds the slot the same way.
$D pointer click "$(x clock)" $by
waitfor '[[ $(popup) == calendar && $($D ipc debug calendar | jq .open) == true ]]' "clock click: '$(popup)'"
$D pointer move "$(x sys)" $by
sleep 0.6
[[ $(popup) == calendar ]] || fail "hover opened '$(popup)' over the calendar"
$D pointer click "$(x clock)" $by
waitfor '[[ $(popup) == "" && $($D ipc debug calendar | jq .open) == false ]]' "second clock click: '$(popup)'"

# Mic: the segment stays "● mic" under the pointer; who is recording shows in a popup after a delay.
away
$D ipc debug privacyFake "vesktop,firefox"
waitfor '[[ $($D ipc bar segment privacy) == true ]]' "privacy segment hidden with a fake mic user"
text0=$($D ipc debug privacy | jq -r .text)
$D pointer move "$(x privacy)" $by
[[ $(popup) == "" ]] || fail "privacy popup opened with no delay: $(popup)"
[[ $($D ipc debug privacy | jq -r .text) == "$text0" ]] || fail "privacy segment changed on hover: $($D ipc debug privacy | jq -r .text)"
waitfor '[[ $(popup) == privacy ]]' "privacy popup did not open"
rows=$($D ipc debug privacy | jq -c .rows)
[[ $rows == '["mic  vesktop, firefox"]' ]] || fail "privacy rows: $rows"
away
$D ipc debug privacyFake ""
waitfor '[[ $(popup) == "" ]]' "privacy popup stayed"

echo "PASS t21-popups"
