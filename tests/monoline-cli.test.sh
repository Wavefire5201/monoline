#!/usr/bin/env bash
# bin/monoline starts the shell through qs with the allocator setting, from a checkout by path and
# installed by config name, and passes ipc calls and the clip-store hook through. Uses a fake qs.
set -euo pipefail
cd "$(dirname "$0")/.."
fail() {
  echo "FAIL: $*"
  exit 1
}
export PATH=$PWD/tests/fixtures/qs-bin:$PATH
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

out=$(bin/monoline)
[[ $out == "MALLOC_CONF=narenas:1 -p $PWD" ]] || fail "checkout start: $out"
out=$(bin/monoline --verbose)
[[ $out == "MALLOC_CONF=narenas:1 -p $PWD --verbose" ]] || fail "qs options: $out"
out=$(bin/monoline ipc brightness step 5)
[[ $out == *"-p $PWD ipc call brightness step 5" ]] || fail "checkout ipc: $out"
out=$(bin/monoline kill)
[[ $out == *"-p $PWD kill" ]] || fail "kill: $out"
[[ $(scripts/run.sh) == "MALLOC_CONF=narenas:1 -p $PWD" ]] || fail "run.sh no longer starts the checkout"

# Installed: /usr/bin/monoline next to no shell.qml, the config under an XDG dir.
mkdir -p "$T/usr/bin" "$T/xdg/quickshell/monoline/scripts"
cp bin/monoline "$T/usr/bin/"
printf '#!/bin/sh\necho "clip-store $*"\n' > "$T/xdg/quickshell/monoline/scripts/clip-store"
chmod +x "$T/xdg/quickshell/monoline/scripts/clip-store"
out=$("$T/usr/bin/monoline")
[[ $out == "MALLOC_CONF=narenas:1 -c monoline" ]] || fail "installed start: $out"
out=$("$T/usr/bin/monoline" ipc launcher toggle)
[[ $out == *"-c monoline ipc call launcher toggle" ]] || fail "installed ipc: $out"
out=$(XDG_CONFIG_HOME=$T/none XDG_CONFIG_DIRS=$T/xdg "$T/usr/bin/monoline" clip-store a)
[[ $out == "clip-store a" ]] || fail "installed clip-store: $out"
echo "monoline-cli.test: all passed"
