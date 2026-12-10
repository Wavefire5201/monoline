#!/usr/bin/env bash
# The AI usage segment is opt-in. With no collector set it stays hidden and nothing is spawned;
# with one set (a fixture that prints fixed JSON) it shows.
set -euo pipefail
cd "$(dirname "$0")/.."
source tests/lib.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t9-config MONOLINE_STATE_DIR=$PWD/.dev/t9-state
seg() { $D ipc bar segment "$1"; }
qpid() { pgrep -g "$(cat .dev/qs.pgid)" -x 'qs|quickshell'; }

rm -rf "$MONOLINE_CONFIG_DIR" "$MONOLINE_STATE_DIR"
$D run
sleep 2
[[ $(seg ai) == false ]] || fail "ai segment visible with no collector"
pgrep -P "$(qpid)" -x uv > /dev/null && fail "uv started with no collector"
grep -q '"aiCollector": ""' "$MONOLINE_CONFIG_DIR/settings.json" || fail "default aiCollector is not empty"

# Opt in: the fixture stands in for a collector (uv runs it as a script).
fx=$PWD/tests/fixtures/fake-ai-collector.py
jq --arg c "$fx" '.aiCollector = $c | .aiOrder = "claude"' "$MONOLINE_CONFIG_DIR/settings.json" > .dev/t9.json
mv .dev/t9.json "$MONOLINE_CONFIG_DIR/settings.json"
for _ in $(seq 1 40); do
  [[ $(seg ai) == true ]] && break
  sleep 0.25
done
[[ $(seg ai) == true ]] || fail "ai segment hidden after setting a collector"

# Its popup has a line per limit, the provider named on its first, and one for a failing provider.
$D ipc bar aiToggle
waitfor '[[ $($D ipc debug ai | jq .open) == true ]]' "ai popup did not open"
got=$($D ipc debug ai | jq -c '[.rows[] | .k]')
[[ $got == '["Session","Weekly","Gemini 5h","Claude/GPT 5h","cx"]' ]] || fail "ai popup rows: $got"
got=$($D ipc debug ai | jq -r '.rows[] | [.s[][0]] | join("")' | sed 's/ *$//')
want="Claude       Session        ██▌░░░  42%  2h 10m  ▲3
             Weekly         ▋░░░░░  10%  3d 4h
Antigravity  Gemini 5h      ░░░░░░   0%  4d 8h   ▲56   wk 93%↑
             Claude/GPT 5h  ░░░░░░   0%  now     ▼100  wk 0%↓
cx           token expired"
[[ $got == "$want" ]] || fail "ai popup text:
$got"
$D ipc bar aiToggle
waitfor '[[ $($D ipc debug ai | jq .open) == false ]]' "ai popup did not close"

# Opting out again hides it.
jq '.aiCollector = ""' "$MONOLINE_CONFIG_DIR/settings.json" > .dev/t9.json
mv .dev/t9.json "$MONOLINE_CONFIG_DIR/settings.json"
sleep 1
[[ $(seg ai) == false ]] || fail "ai segment still visible after clearing the collector"
echo "PASS t9"
