#!/usr/bin/env bash
# scripts/link-fetch.py never reaches a private address, however it is spelled. Offline: every case is
# refused before any connection.
set -euo pipefail
cd "$(dirname "$0")/.."
fail() { echo "FAIL: $*"; exit 1; }
for url in http://127.0.0.1/ http://127.1:8080/ http://0x7f.0.0.1/ http://2130706433/ http://localhost/ \
           http://10.0.0.1/ http://192.168.1.20:8080/ http://[::1]/ http://[::ffff:127.0.0.1]/ http://169.254.169.254/latest; do
  out=$(python3 -I scripts/link-fetch.py page "$url" || true)
  [[ $(jq -r .reason <<<"$out") == private ]] || fail "$url → $out"
done
[[ $(python3 -I scripts/link-fetch.py page "https://user:pw@example.com/" | jq -r .reason) == secret ]] || fail "credentials in URL not refused"
[[ $(python3 -I scripts/link-fetch.py page "file:///etc/passwd" | jq -r .reason) == scheme ]] || fail "file:// not refused"
# Only the tags LinkMeta reads (<title>, <meta>, <link>) go back to the shell, at most 64 KB: page
# bodies piped through QML cost ~35 MB of malloc that never came back.
python3 -I -c '
import importlib.util, sys
spec = importlib.util.spec_from_file_location("lf", sys.argv[1]); lf = importlib.util.module_from_spec(spec); spec.loader.exec_module(lf)
page = ("<html><HEAD><title>T &amp; t</title><script>" + "x" * 500000 + "</script>"
        "<meta property=\"og:title\" content=\"Hex\"><style>" + "y" * 90000 + "</style>"
        "<link rel=\"icon\" href=\"/f.ico\"></HEAD><body><meta name=\"ignored\" content=\"z\">" + "b" * 900000 + "</body>")
out = lf.head_tags(page)
assert out == "<title>T &amp; t</title>\n<meta property=\"og:title\" content=\"Hex\">\n<link rel=\"icon\" href=\"/f.ico\">", repr(out[:300])
huge = "<head>" + ("<meta name=\"k\" content=\"" + "v" * 100 + "\">") * 2000
assert len(lf.head_tags(huge)) <= 65536, len(lf.head_tags(huge))
print("ok")
' scripts/link-fetch.py | grep -qx ok || fail "head_tags does not reduce the page to its title/meta/link tags"
echo "PASS link-fetch"
