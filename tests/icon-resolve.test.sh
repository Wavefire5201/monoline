#!/usr/bin/env bash
# scripts/icon-resolve.py: theme → Inherits → hicolor → pixmaps; scalable SVG preferred, else the PNG
# nearest 48 px; absolute paths pass through; unknown names are left out.
set -euo pipefail
cd "$(dirname "$0")/.."
fail() {
  echo "FAIL: $*"
  exit 1
}
T=$PWD/.dev/icon-test
rm -rf "${T:?}"
mkdir -p "$T"
mk() {
  mkdir -p "$(dirname "$T/$1")"
  : > "$T/$1"
}

mkdir -p "$T/share/icons/Child"
cat > "$T/share/icons/Child/index.theme" << 'EOF'
[Icon Theme]
Name=Child
Inherits=Parent
Directories=16x16/apps,64x64/apps
[16x16/apps]
Size=16
Type=Fixed
[64x64/apps]
Size=64
Type=Fixed
EOF
mkdir -p "$T/share/icons/Parent" "$T/share/icons/hicolor"
cat > "$T/share/icons/Parent/index.theme" << 'EOF'
[Icon Theme]
Name=Parent
Directories=scalable/apps
[scalable/apps]
Size=48
Type=Scalable
EOF
cat > "$T/share/icons/hicolor/index.theme" << 'EOF'
[Icon Theme]
Name=Hicolor
Directories=48x48/apps
[48x48/apps]
Size=48
Type=Fixed
EOF
mk share/icons/Child/16x16/apps/kitty.png
mk share/icons/Child/64x64/apps/kitty.png
mk share/icons/Parent/scalable/apps/kitty.svg   # child theme wins over a parent SVG
mk share/icons/Parent/scalable/apps/spotify.svg # only in the parent
mk share/icons/hicolor/48x48/apps/steam.png     # only in hicolor
mk pixmaps/legacy.xpm                           # only in pixmaps
mk abs/thing.png

out=$(printf '%s\n' kitty spotify steam legacy "$T/abs/thing.png" nope |
  XDG_DATA_HOME="$T/none" XDG_DATA_DIRS="$T/share" MONOLINE_PIXMAPS="$T/pixmaps" \
    python3 scripts/icon-resolve.py --theme Child)
get() { jq -r --arg k "$1" '.icons[$k] // "MISSING"' <<< "$out"; }

[[ $(jq -r .theme <<< "$out") == Child ]] || fail "theme not echoed"
[[ $(get kitty) == "$T/share/icons/Child/64x64/apps/kitty.png" ]] || fail "kitty: $(get kitty) (want Child 64px, nearest 48)"
[[ $(get spotify) == "$T/share/icons/Parent/scalable/apps/spotify.svg" ]] || fail "spotify: $(get spotify)"
[[ $(get steam) == "$T/share/icons/hicolor/48x48/apps/steam.png" ]] || fail "steam: $(get steam)"
[[ $(get legacy) == "$T/pixmaps/legacy.xpm" ]] || fail "legacy: $(get legacy)"
[[ $(get "$T/abs/thing.png") == "$T/abs/thing.png" ]] || fail "absolute path not passed through"
[[ $(get nope) == MISSING ]] || fail "unknown name resolved to $(get nope)"
# Names as arguments; --cache merges into the file (same theme) and creates its directory.
c="$T/cache/sub/icons.json"
env XDG_DATA_HOME="$T/none" XDG_DATA_DIRS="$T/share" MONOLINE_PIXMAPS="$T/pixmaps" \
  python3 scripts/icon-resolve.py --theme Child --cache "$c" kitty > /dev/null
out=$(env XDG_DATA_HOME="$T/none" XDG_DATA_DIRS="$T/share" MONOLINE_PIXMAPS="$T/pixmaps" \
  python3 scripts/icon-resolve.py --theme Child --cache "$c" steam)
[[ $(jq -r '.icons | keys | join(",")' "$c") == kitty,steam ]] || fail "cache did not merge: $(cat "$c")"
[[ $(jq -r '.icons | keys | join(",")' <<< "$out") == kitty,steam ]] || fail "stdout is not the merged map"
# --fresh starts over (first run of a session, picks up a theme change).
env XDG_DATA_HOME="$T/none" XDG_DATA_DIRS="$T/share" MONOLINE_PIXMAPS="$T/pixmaps" \
  python3 scripts/icon-resolve.py --theme Child --cache "$c" --fresh spotify > /dev/null
[[ $(jq -r '.icons | keys | join(",")' "$c") == spotify ]] || fail "--fresh kept old entries: $(cat "$c")"
# --raster: SVGs and large PNGs become small PNGs; the map points at them; --fresh prunes stale rasters.
mkdir -p "$T/share/icons/Parent/scalable/apps" "$T/share/icons/hicolor/48x48/apps"
printf '<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512"><rect width="512" height="512" fill="#a7c080"/></svg>' \
  > "$T/share/icons/Parent/scalable/apps/spotify.svg"
magick -size 256x256 xc:'#7fbbb3' "$T/share/icons/hicolor/48x48/apps/steam.png"
r="$T/raster"
rc="$T/cache/raster.json"
mkdir -p "$r"
: > "$r/stale.png"
out=$(env XDG_DATA_HOME="$T/none" XDG_DATA_DIRS="$T/share" MONOLINE_PIXMAPS="$T/pixmaps" \
  python3 scripts/icon-resolve.py --theme Child --cache "$rc" --fresh --raster "$r" spotify steam)
sp=$(jq -r .icons.spotify <<< "$out")
st=$(jq -r .icons.steam <<< "$out")
[[ $sp == "$r"/*.png && -f $sp ]] || fail "spotify not rasterised: $sp"
[[ $st == "$r"/*.png && -f $st ]] || fail "steam not shrunk: $st"
[[ $(magick identify -format '%wx%h' "$sp") == 64x64 ]] || fail "spotify raster is $(magick identify -format '%wx%h' "$sp")"
[[ $(magick identify -format '%wx%h' "$st") == 64x64 ]] || fail "steam raster is $(magick identify -format '%wx%h' "$st")"
[[ ! -e $r/stale.png ]] || fail "--fresh left a stale raster"
echo "PASS icon-resolve"
