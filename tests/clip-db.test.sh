#!/usr/bin/env bash
# scripts/clip-db: storing, deduplication, kinds, pins, deletes, retention, thumbnails and the one-time
# cliphist import, on a temporary state dir with fake hyprctl and cliphist.
set -euo pipefail
cd "$(dirname "$0")/.."
fail() {
  echo "FAIL: $*"
  exit 1
}
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export MONOLINE_STATE_DIR=$T/state MONOLINE_CONFIG_DIR=$T/config FAKE_HYPR=$T/hypr
# init imports cliphist's history: never the live one (the import test below uses a fake cliphist).
export CLIPHIST_DB_PATH=$T/no-cliphist/db
mkdir -p "$FAKE_HYPR" "$MONOLINE_CONFIG_DIR" "$T/bin"
echo '{"class":"kitty"}' > "$FAKE_HYPR/active"
export PATH=$PWD/tests/fixtures/hypr-bin:$T/bin:$PATH
db() { python3 -I scripts/clip-db "$@"; }
q() { sqlite3 "$MONOLINE_STATE_DIR/clipboard.db" "$1"; }

printf 'first\nsecond line\n' | scripts/clip-store
[[ $(db list) == $'1\tfirst second line' ]] || fail "list: $(db list)"
[[ $(db get 1 | od -c) == "$(printf 'first\nsecond line\n' | od -c)" ]] || fail "get is not the exact bytes"
[[ $(q "select kind, app, chars, words, lines from clips") == "text|kitty|18|3|2" ]] || fail "row: $(q 'select kind, app, chars, words, lines from clips')"
[[ -s $MONOLINE_STATE_DIR/clipboard.stamp ]] || fail "no stamp written"

# A repeat moves the entry to the top and keeps the app it was first copied from.
printf 'other' | scripts/clip-store
echo '{"class":"firefox"}' > "$FAKE_HYPR/active"
rm -f "$FAKE_HYPR/n"
printf 'first\nsecond line\n' | scripts/clip-store
[[ $(db list | cut -f1 | tr '\n' ' ') == "1 2 " ]] || fail "repeat not moved to the top: $(db list)"
[[ $(q "select count(*) from clips") == 2 ]] || fail "repeat stored twice"
[[ $(q "select app from clips where id = 1") == kitty ]] || fail "repeat changed the app"

# Password-manager copies and empty ones are not stored.
CLIPBOARD_STATE=sensitive scripts/clip-store <<< 'hunter2'
printf '  \n' | scripts/clip-store
[[ $(q "select count(*) from clips") == 2 ]] || fail "sensitive or blank copy stored"

# Kinds.
for s in 'https://example.com/a?b=1' '#a7c080' 'rgb(1, 2, 3)' 'file:///etc/hostname' 'plain words'; do printf '%s' "$s" | scripts/clip-store; done
[[ $(q "select kind from clips order by id" | tr '\n' ' ') == "text text link color color file text " ]] || fail "kinds: $(q 'select kind from clips order by id' | tr '\n' ' ')"
magick -size 64x32 xc:'#7fbbb3' png:- | scripts/clip-store
img=$(q "select id from clips where kind = 'image'")
[[ $(q "select mime, preview, w, h from clips where id = $img") == "image/png|image png 64x32|64|32" ]] || fail "image row: $(q "select mime, preview, w, h from clips where id = $img")"
[[ $(db thumbs "$T/thumbs" "$img") == "$img" && -s $T/thumbs/$img.png ]] || fail "no thumbnail"
# A PNG is stored as it is (Qt reads it); the output names the entry and the file.
[[ $(db full "$T/thumbs" "$img") == "$img $T/thumbs/$img.full.png" && -s $T/thumbs/$img.full.png ]] || fail "no full image"
# A big JPEG (a photo from Discord, say) is written as the JPEG itself, not converted.
magick -size 3000x4000 plasma:fractal -quality 80 jpg:- | scripts/clip-store
jpg=$(q "select id from clips where mime = 'image/jpeg'")
[[ $(db full "$T/thumbs" "$jpg") == "$jpg $T/thumbs/$jpg.full.jpg" ]] || fail "jpeg full: $(db full "$T/thumbs" "$jpg")"
[[ $(sha1sum < "$T/thumbs/$jpg.full.jpg") == $(db get "$jpg" | sha1sum) ]] || fail "jpeg full is not the stored bytes"

# Pins stay first under newer copies; unpin puts the entry back in time order.
db pin 2
printf 'newest' | scripts/clip-store
[[ $(db list | head -1 | cut -f1) == 2 ]] || fail "pinned entry not first: $(db list | head -2)"
db unpin 2
[[ $(db list | head -1 | cut -f2) == newest ]] || fail "unpinned entry still first"

# Deletes.
db delete "$img"
[[ $(q "select count(*) from clips where id = $img") == 0 ]] || fail "delete"
db init "$T/thumbs" > /dev/null
[[ ! -e $T/thumbs/$img.png ]] || fail "thumbnail of a deleted entry not pruned by init"
[[ $(db delete-app nosuchapp) == 0 && $(db delete-app firefox) -ge 1 ]] || fail "delete-app"
[[ $(q "select count(*) from clips where app = 'firefox'") == 0 ]] || fail "delete-app left firefox entries"

# Retention: clipboardKeepDays drops old unpinned entries on the next copy; pins stay.
q "update clips set last_at = last_at - 3 * 86400000"
db pin "$(q 'select min(id) from clips')"
echo '{"clipboardKeepDays": 2}' > "$MONOLINE_CONFIG_DIR/settings.json"
printf 'fresh' | scripts/clip-store
[[ $(q "select count(*) from clips") == 2 ]] || fail "retention kept $(q 'select count(*) from clips'), want the pin and the fresh copy"
rm "$MONOLINE_CONFIG_DIR/settings.json"

# The cliphist import: once, oldest first, with clip-meta.tsv's times and apps, and the old pins.
export MONOLINE_STATE_DIR=$T/import
mkdir -p "$MONOLINE_STATE_DIR/pins"
cat > "$T/bin/cliphist" << 'EOF'
#!/bin/sh
case $1 in
  list) printf '3\tnewest\n2\tmiddle\n1\toldest\n' ;;
  decode) case $2 in 1) printf oldest ;; 2) printf middle ;; 3) printf newest ;; esac ;;
esac
EOF
chmod +x "$T/bin/cliphist"
printf '1\t1000\tfoot\t6\t1\t1\n3\t3000\t-\t6\t1\t1\n' > "$MONOLINE_STATE_DIR/clip-meta.tsv"
printf 'pinned text' > "$MONOLINE_STATE_DIR/pins/5.bin"
echo '[{"key": "pinned text", "file": "5.bin", "at": 4000}]' > "$MONOLINE_STATE_DIR/pins/pins.json"
db init > /dev/null
[[ $(db list | cut -f2 | tr '\n' '|') == "pinned text|newest|middle|oldest|" ]] || fail "import order: $(db list | cut -f2 | tr '\n' '|')"
[[ $(q "select last_at, app from clips where preview = 'oldest'") == "1000000|foot" ]] || fail "import meta: $(q "select last_at, app from clips where preview = 'oldest'")"
[[ $(q "select last_at from clips where preview = 'middle'") == 2999999 ]] || fail "time of an entry without meta"
db init > /dev/null
[[ $(q "select count(*) from clips") == 4 ]] || fail "import ran twice"
echo "clip-db.test: all passed"
