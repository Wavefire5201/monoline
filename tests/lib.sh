#!/usr/bin/env bash
# Helpers for the nested tests (t*.sh), sourced from the repo root.
D=scripts/dev-nested.sh
# The shell imports cliphist's history once into a new store: never the live one.
export CLIPHIST_DB_PATH=$PWD/.dev/clip/db
# The clipboard history (scripts/clip-db) under the test's MONOLINE_STATE_DIR: id<TAB>preview, newest first.
clips() { python3 -I scripts/clip-db list; }

# Fails the test, naming the line(s) it was called from.
fail() {
  echo "FAIL: $* (line ${BASH_LINENO[*]})"
  exit 1
}

# waitfor CONDITION MESSAGE [TRIES]: evaluates CONDITION every 0.25 s, 40 tries by default.
waitfor() {
  local cond=$1 msg=$2 n=${3:-40}
  for _ in $(seq 1 "$n"); do
    eval "$cond" && return 0
    sleep 0.25
  done
  fail "$msg"
}

L() { $D ipc launcher "$@"; }

# Runs a client inside the nested session.
nested() { (
  set -a
  source .dev/nested.env
  "$@"
); }

# Fails on QML errors in the dev instance's log.
errors() { $D log | grep -E 'ReferenceError|TypeError|is not a type|Cannot assign|Unable to assign|is not defined' && fail "QML errors in log" || true; }
