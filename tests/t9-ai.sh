#!/usr/bin/env bash
# Task 9: the AI usage segment is opt-in. With no collector set it stays hidden and nothing is spawned;
# with one set (a fixture that prints fixed JSON) it shows.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export HAIRLINE_CONFIG_DIR=$PWD/.dev/t9-config HAIRLINE_STATE_DIR=$PWD/.dev/t9-state
fail() { echo "FAIL: $*"; exit 1; }
seg() { $D ipc bar segment "$1"; }
qpid() { pgrep -g "$(cat .dev/qs.pgid)" -x qs; }

rm -rf "$HAIRLINE_CONFIG_DIR" "$HAIRLINE_STATE_DIR"
$D run
sleep 2
[[ $(seg ai) == false ]] || fail "ai segment visible with no collector"
pgrep -P "$(qpid)" -x uv >/dev/null && fail "uv started with no collector"
grep -q '"aiCollector": ""' "$HAIRLINE_CONFIG_DIR/settings.json" || fail "default aiCollector is not empty"

# Opt in: the fixture stands in for a collector (uv runs it as a script).
fx=$PWD/tests/fixtures/fake-ai-collector.py
jq --arg c "$fx" '.aiCollector = $c | .aiOrder = "claude"' "$HAIRLINE_CONFIG_DIR/settings.json" > .dev/t9.json
mv .dev/t9.json "$HAIRLINE_CONFIG_DIR/settings.json"
for _ in $(seq 1 40); do [[ $(seg ai) == true ]] && break; sleep 0.25; done
[[ $(seg ai) == true ]] || fail "ai segment hidden after setting a collector"

# Opting out again hides it.
jq '.aiCollector = ""' "$HAIRLINE_CONFIG_DIR/settings.json" > .dev/t9.json
mv .dev/t9.json "$HAIRLINE_CONFIG_DIR/settings.json"
sleep 1
[[ $(seg ai) == false ]] || fail "ai segment still visible after clearing the collector"
echo "PASS t9"
