#!/usr/bin/env bash
# Clipboard search covers the whole history: a match deep in an entry's text, under more entries than the
# shell keeps in memory, still shows; type: and app: filter. Uses private state and cache dirs.
set -euo pipefail
cd "$(dirname "$0")/.."
source tests/lib.sh
export MONOLINE_CONFIG_DIR=$PWD/.dev/t19-config MONOLINE_STATE_DIR=$PWD/.dev/t19-state MONOLINE_CACHE_DIR=$PWD/.dev/t19-cache
rm -rf "$MONOLINE_CONFIG_DIR" "$MONOLINE_STATE_DIR" "$MONOLINE_CACHE_DIR"
db=$MONOLINE_STATE_DIR/clipboard.db

# Oldest: a long text whose match is past its preview, an image, a link; then 520 newer entries.
printf '%sthe quokka hides here' "$(printf 'filler %.0s' $(seq 1 150))" | scripts/clip-store
magick -size 64x64 xc:'#e69875' png:- | scripts/clip-store
printf 'https://example.org/t19' | scripts/clip-store
sqlite3 "$db" "UPDATE clips SET app = 't19app' WHERE kind = 'link'"
sqlite3 "$db" "WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < 520)
  INSERT INTO clips(hash, mime, kind, data, search, preview, bytes, app, first_at, last_at)
  SELECT 'h' || i, 'text/plain', 'text', CAST('newer ' || i AS BLOB), 'newer ' || i, 'newer ' || i, 8, '', 9e12 + i, 9e12 + i FROM n"

$D run
search() {
  L close
  L open clip
  waitfor '[[ $(L isOpen) == true && $(L settled) == true ]]' "launcher did not open"
  $D type "$1"
}
search 'quokka'
waitfor '[[ $(L results | head -1) == filler* ]]' "deep match not found: $(L results | head -3 | tr '\n' '|')"
[[ $(L results | wc -l) == 1 ]] || fail "quokka matched $(L results | wc -l) rows"

search 'type:image'
waitfor '[[ $(L results | wc -l) == 1 && $(L results | head -1) == image* ]]' "type:image: $(L results | head -3 | tr '\n' '|')"

search 'app:t19app'
waitfor '[[ $(L results | wc -l) == 1 && $(L results | head -1) == *t19* ]]' "app filter: $(L results | head -3 | tr '\n' '|')"

# Words from the newest entries still come from memory at once, ranked as before.
search 'newer 520'
waitfor '[[ $(L results | head -1) == "newer 520" ]]' "newest match not first: $(L results | head -3 | tr '\n' '|')"
L close
errors
echo "PASS t19"
