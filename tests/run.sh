#!/usr/bin/env bash
# Runs every test: node and shell unit tests, then the nested-Hyprland QML checks.
#   tests/run.sh          everything (needs Hyprland and Quickshell)
#   tests/run.sh --unit   unit tests only (node, python3, jq, ImageMagick, librsvg, qalc; what CI runs)
set -euo pipefail
cd "$(dirname "$0")/.."
for t in tests/*.test.mjs; do [[ -e $t ]] && node "$t"; done
for t in tests/*.test.sh; do [[ -e $t ]] && bash "$t"; done
[[ ${1:-} == --unit ]] && exit 0
for t in tests/t[0-9]*.sh; do bash "$t"; done
