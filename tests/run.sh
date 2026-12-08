#!/usr/bin/env bash
# Runs every test: node and shell unit tests, then the nested-Hyprland QML checks.
set -euo pipefail
cd "$(dirname "$0")/.."
for t in tests/*.test.mjs; do [[ -e $t ]] && node "$t"; done
for t in tests/*.test.sh; do [[ -e $t ]] && bash "$t"; done
for t in tests/t[0-9]*.sh; do bash "$t"; done
