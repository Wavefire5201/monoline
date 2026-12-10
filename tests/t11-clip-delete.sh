#!/usr/bin/env bash
# Task 11: the clipboard list is current the moment it opens: a deleted entry (^x) leaves at once with the
# selection kept in place, and an entry just copied is first on the next open.
set -euo pipefail
cd "$(dirname "$0")/.."
D=scripts/dev-nested.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t11-config MONOLINE_STATE_DIR=$PWD/.dev/t11-state MONOLINE_CACHE_DIR=$PWD/.dev/t11-cache
export CLIPHIST_DB_PATH=$PWD/.dev/t11-clip/db
fail() {
  echo "FAIL: $*"; exit 1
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

rm -rf .dev/t11-clip "$MONOLINE_CONFIG_DIR" "$MONOLINE_STATE_DIR" "$MONOLINE_CACHE_DIR"
mkdir -p .dev/t11-clip
for w in one two three four; do printf 'entry %s' "$w" | cliphist store; done

$D run
L open clip
waitfor '[[ $(L results | wc -l) == 4 ]]' "want 4 rows, got: $(L results | tr '\n' '|')"
$D type -k Down
sleep 0.3
[[ $(L selected) == 1 ]] || fail "selected $(L selected), want 1"
$D type -M ctrl x -m ctrl
# No waiting: the row has to be gone by the time the key has been handled.
n=$(L results | wc -l)
[[ $n == 3 ]] || fail "deleted row still listed right after ^x ($n rows: $(L results | tr '\n' '|'))"
[[ $(L selected) == 1 ]] || fail "selection jumped to $(L selected) after delete, want 1 (the next entry)"
[[ $(L results | sed -n 2p) == "entry two" ]] || fail "row 2 is '$(L results | sed -n 2p)', want 'entry two'"
sleep 1
[[ $(cliphist list | wc -l) == 3 ]] || fail "cliphist still has $(cliphist list | wc -l) entries"
L close

# Copy an older entry (⇧↵ closes), with the real wl-paste hook storing it like a live session does.
nested() { (
  set -a
  source .dev/nested.env
  "$@"
); }
nested wl-copy --clear
nested setsid wl-paste --type text --watch scripts/clip-store > /dev/null 2>&1 &
watcher=$!
trap 'kill $watcher 2>/dev/null' EXIT
sleep 0.5
before=$(cliphist list | wc -l)
L open clip
waitfor '[[ $(L results | sed -n 3p) == "entry one" ]]' "row 3 is '$(L results | sed -n 3p)', want 'entry one'"
$D type -k Down -k Down
sleep 0.2
$D type -M shift -k Return -m shift
waitfor '[[ $(L isOpen) == false ]]' "⇧↵ did not close"
L open clip
waitfor '[[ $(L settled) == true ]]' "launcher did not settle"
# Right away, not once a background refresh lands.
[[ $(L results | head -1) == "entry one" ]] || fail "first row on reopen is '$(L results | head -1)', want the entry just copied"
sleep 1.5
[[ $(L results | head -1) == "entry one" ]] || fail "first row became '$(L results | head -1)' after the list reloaded"
[[ $(cliphist list | head -1 | cut -f2) == "entry one" ]] || fail "the hook did not store the copy"
[[ $(cliphist list | wc -l) == "$before" ]] || fail "cliphist has $(cliphist list | wc -l) entries, want $before (deduplicated)"
L close

# Copied from elsewhere while closed (an emoji, an answer, any app): first on the next open, right away.
printf 'copied elsewhere' | nested wl-copy
waitfor '[[ $(cliphist list | head -1 | cut -f2) == "copied elsewhere" ]]' "the hook did not store the outside copy"
sleep 0.3
L open clip
waitfor '[[ $(L settled) == true ]]' "launcher did not settle"
[[ $(L results | head -1) == "copied elsewhere" ]] || fail "first row on open is '$(L results | head -1)', want the outside copy"
L close
echo "PASS t11"
