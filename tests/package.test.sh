#!/usr/bin/env bash
# The package's install step (PKGBUILD package()) ships every module shell.qml and the rest import:
# each `import qs.X` has its folder X in the installed tree.
set -euo pipefail
cd "$(dirname "$0")/.."
fail() {
  echo "FAIL: $*"
  exit 1
}
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
ln -s "$PWD" "$T/monoline"
(
  set +u
  source packaging/arch/PKGBUILD
  pkgdir=$T/pkg
  cd "$T"
  package
) > /dev/null
dest=$T/pkg/etc/xdg/quickshell/monoline
[[ -f $dest/shell.qml ]] || fail "no shell.qml in the package"
missing=$(grep -rhoE '^import qs\.[A-Za-z]+' "$dest" --include='*.qml' | sort -u | sed 's/import qs\.//' |
  while read -r m; do [[ -d $dest/$m ]] || echo "$m"; done)
[[ -z $missing ]] || fail "imported but not packaged: $missing"
[[ ! -e $dest/tests ]] || fail "tests packaged"
[[ ! -e $dest/scripts/dev-nested.sh ]] || fail "dev scripts packaged"
echo "PASS package"
