#!/usr/bin/env bash
# Lint: QML (qmllint), JS (biome), Python (ruff), shell (shellcheck, shfmt).
#   scripts/lint.sh         check everything; exit 1 on any finding
#   scripts/lint.sh --fix   apply the formatters (and ruff's safe fixes) first, then check
# QML is linted but not formatted: Qt 6.12's qmlformat splits every object literal over several lines
# and joins commented ternary chains, which reads worse than the code it replaces.
# Needs qt6-declarative, quickshell, jq, diffutils, biome, ruff, shellcheck and shfmt (the last two fall back to uvx).
set -euo pipefail
cd "$(dirname "$0")/.."
fix=false
[[ ${1:-} == --fix ]] && fix=true
QT=${QT_BIN:-/usr/lib/qt6/bin}
QML_DIR=${QML_DIR:-/usr/lib/qt6/qml}
out=.dev/lint
rm -rf "$out" && mkdir -p "$out/js"
status=0
section() { printf '\n== %s\n' "$1"; }
bad() { status=1; }

# Tracked and new files, not ignored ones.
files() { git ls-files --cached --others --exclude-standard "$@"; }
mapfile -t qml < <(files '*.qml')
mapfile -t js < <(files 'Helpers/*.js')
mapfile -t mjs < <(files '*.mjs')
# Python: *.py, and extensionless scripts by their #! line (scripts/clip-db).
mapfile -t py < <(files | while read -r f; do [[ -f $f && ($f == *.py || ($f != *.* && $(head -c 40 "$f" | tr -d '\0') =~ ^\#!.*python)) ]] && echo "$f"; done)
mapfile -t sh < <(files | while read -r f; do [[ -f $f && $(head -c 32 "$f" | tr -d '\0') =~ ^\#!.*sh ]] && echo "$f"; done)

tool() { if command -v "$1" > /dev/null; then "$@"; else uvx --quiet --from "$1-py" "$@"; fi; }

# Helpers are QML JavaScript; biome can't parse `.pragma library`, so it sees that line as a comment.
hide() { sed '1s|^\.pragma library$|// .pragma library|' "$1"; }
show() { sed '1s|^// \.pragma library$|.pragma library|'; }

if $fix; then
  for f in "${js[@]}"; do
    hide "$f" | biome format --stdin-file-path=x.js | show > "$out/fmt.js" && cp "$out/fmt.js" "$f"
  done
  biome format --write "${mjs[@]}" > /dev/null
  ruff check --fix --quiet "${py[@]}" || true
  ruff format --quiet "${py[@]}"
  tool shfmt -w "${sh[@]}"
fi

section "qmllint"
# Quickshell serves a config's own modules (qs.Bar, qs.Services…) from a virtual tree; build one here.
vfs=$out/vfs/qs
for f in "${qml[@]}" "${js[@]}"; do mkdir -p "$vfs/$(dirname "$f")" && cp "$f" "$vfs/$f"; done
shopt -s nullglob
for d in "$vfs"/*/; do
  {
    echo "module qs.$(basename "$d")"
    for f in "$d"*.qml; do
      t=$(basename "$f" .qml)
      if grep -q '^pragma Singleton' "$f"; then echo "singleton $t 1.0 $t.qml"; else echo "$t 1.0 $t.qml"; fi
    done
  } > "$d/qmldir"
done
echo "module qs" > "$vfs/qmldir"
# Quickshell.Hyprland only re-exports four submodules, and qmllint gives up on a module whose own
# type file is empty. Flatten their types into one module ahead of the installed copy.
hypr=$out/overlay/Quickshell/Hyprland
mkdir -p "$hypr"
{
  echo "module Quickshell.Hyprland"
  for t in "$QML_DIR"/Quickshell/Hyprland/_*/*.qmltypes; do cp "$t" "$hypr/" && echo "typeinfo $(basename "$t")"; done
  echo "depends QtQuick"
  echo "depends Quickshell"
} > "$hypr/qmldir"
# Absolute paths: with relative ones qmllint misses each file's own qmldir and flags every singleton.
# --bare: QML_DIR is the system path; read twice, a Quickshell built with `export` in its qmldirs
# loses PostReloadHook.
(cd "$vfs" && "$QT/qmllint" --bare -I ../../overlay -I .. -I "$QML_DIR" --json "$PWD/../../qmllint.json" "${qml[@]/#/$PWD/}" > /dev/null 2>&1) || true
jq -r '.files[] | .filename as $f | .warnings[]
  | "\($f | sub(".*/vfs/qs/"; "")):\(.line // 0):\(.column // 0): [\(.id)] \(.message)"' "$out/qmllint.json" > "$out/qmllint.txt"
if [[ -s $out/qmllint.txt ]]; then
  cat "$out/qmllint.txt"
  bad
fi

section "qml js"
# Modern JS that Qt's engine lacks; qmllint doesn't flag it and it only fails at run time.
if grep -nE 'Object\.fromEntries\(|\.flatMap\(|\?\?=' "${qml[@]}" "${js[@]}"; then bad; fi

section "biome"
for f in "${js[@]}"; do hide "$f" > "$out/js/$(basename "$f")"; done
biome lint --reporter=summary "$out/js" "${mjs[@]}" || bad
for f in "${js[@]}"; do
  hide "$f" | biome format --stdin-file-path=x.js 2> /dev/null | show > "$out/fmt.js"
  cmp -s "$f" "$out/fmt.js" || {
    echo "$f: not formatted (scripts/lint.sh --fix)"
    bad
  }
done
biome format "${mjs[@]}" > /dev/null 2>&1 || {
  echo "tests/*.mjs: not formatted (scripts/lint.sh --fix)"
  bad
}

section "ruff"
ruff check --quiet "${py[@]}" || bad
ruff format --check --quiet "${py[@]}" || bad

section "shell"
tool shellcheck -x "${sh[@]}" || bad
tool shfmt -d "${sh[@]}" || bad

echo
if ((status)); then echo "lint: problems found"; else echo "lint: clean"; fi
exit "$status"
