#!/usr/bin/env python3
"""Fetch a page or image for the clipboard link cards without ever reaching a private address.

  link-fetch.py page  <url>                   -> {"ok", "url", "status", "type", "body"} on stdout
  link-fetch.py image <url> <out> <maxbytes>  -> writes <out> (kept if already there), {"ok"} on stdout

Every hop resolves the host first and refuses unless every address is public (no loopback, RFC 1918,
link-local, CGNAT, unspecified, multicast, IPv6 ULA/link-local; IPv4-mapped IPv6 is unwrapped). The
checked address is pinned with `curl --connect-to ::<ip>:<port>`, which applies whatever host curl
parses out of the URL, so neither DNS changes nor a Python/curl URL-parsing difference can send the
request elsewhere. Non-ASCII hosts are converted to ASCII (IDNA) once and used for both. Redirects are
followed here one hop at a time so each target gets the same check. Odd IP spellings
("0x7f.1", "2130706433") are covered because they go through the same resolver curl would use.
Failures print {"ok": false, "reason": "private" | "dns" | "scheme" | "secret" | "redirects" | "http" | ...}.
"""

import ipaddress
import json
import os
import re
import socket
import subprocess
import sys
import tempfile
import time
from urllib.parse import urljoin, urlsplit

UA = (
    "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36"
    " monoline-link-preview"
)
MAX_HOPS = 5


class Refused(Exception):
    pass


def public_address(host, port):
    try:
        infos = socket.getaddrinfo(host, port, type=socket.SOCK_STREAM)
    except (socket.gaierror, UnicodeError):
        raise Refused("dns") from None
    addresses = []
    for *_, sockaddr in infos:
        raw = str(sockaddr[0]).split("%")[0]
        ip = ipaddress.ip_address(raw)
        mapped = getattr(ip, "ipv4_mapped", None)
        if mapped:
            ip = mapped
        if not ip.is_global or ip.is_multicast:
            raise Refused("private")  # any private answer refuses the host, not just the first
        addresses.append(raw)
    if not addresses:
        raise Refused("dns")
    return addresses[0]


def check(url):
    """(url, port, address): the URL rebuilt with an ASCII host, and the public address to pin."""
    parts = urlsplit(url)
    if parts.scheme not in ("http", "https") or not parts.hostname:
        raise Refused("scheme")
    if parts.username or parts.password:
        raise Refused("secret")
    try:
        port = parts.port or (443 if parts.scheme == "https" else 80)
        host = parts.hostname if parts.hostname.isascii() else parts.hostname.encode("idna").decode("ascii")
    except (ValueError, UnicodeError):
        raise Refused("scheme") from None
    netloc = (f"[{host}]" if ":" in host else host) + (f":{parts.port}" if parts.port else "")
    return parts._replace(netloc=netloc).geturl(), port, public_address(host, port)


def last_response(headers):
    """Status, content type and Location of the last response in a curl -D dump."""
    status, ctype, location = 0, "", ""
    for line in headers.splitlines():
        if line.startswith("HTTP/"):
            status, ctype, location = int((line.split() + ["0", "0"])[1] or 0), "", ""
        elif ":" in line:
            name, value = line.split(":", 1)
            name = name.strip().lower()
            if name == "content-type":
                ctype = value.strip()
            elif name == "location":
                location = value.strip()
    return status, ctype, location


def fetch(url, max_bytes, accept, seconds):
    deadline = time.monotonic() + seconds
    for _ in range(MAX_HOPS + 1):
        url, port, address = check(url)
        remaining = deadline - time.monotonic()
        if remaining <= 0.2:
            raise Refused("timeout")
        pinned = f"[{address}]" if ":" in address else address
        with tempfile.NamedTemporaryFile() as hdr:
            # --connect-to with an empty source matches every host, so curl can't fall back to its own DNS
            cmd = [
                "curl",
                "-s",
                "--max-time",
                f"{remaining:.1f}",
                "--max-redirs",
                "0",
                "--proto",
                "=http,https",
                "--connect-to",
                f"::{pinned}:{port}",
                "-A",
                UA,
                "-H",
                "Accept: " + accept,
                "-D",
                hdr.name,
                "-o",
                "-",
                "--",
                url,
            ]
            proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
            body = proc.stdout.read(max_bytes + 1)  # stops reading at the cap; curl is then killed
            if proc.poll() is None:
                proc.kill()
            proc.wait()
            with open(hdr.name, "rb") as f:
                status, ctype, location = last_response(f.read().decode("latin-1"))
        if 300 <= status < 400 and location:
            url = urljoin(url, location)
            continue
        return url, status, ctype, body[:max_bytes]
    raise Refused("redirects")


TAGS_CAP = 64 * 1024
TAG = re.compile(r"<title[^>]*>.*?</title>|<meta\b[^>]*>|<link\b[^>]*>", re.I | re.S)


def head_tags(html):
    """Only what LinkMeta.parseHtml reads: the head's <title>, <meta> and <link> tags, one per line,
    whole tags only, at most TAGS_CAP chars. Page bodies piped through QML cost ~35 MB of malloc."""
    end = html.lower().find("</head>")
    out, size = [], 0
    for m in TAG.finditer(html, 0, end if end >= 0 else len(html)):
        size += len(m.group(0)) + 1
        if size > TAGS_CAP:
            break
        out.append(m.group(0))
    return "\n".join(out)


def decode(body, ctype):
    charset = "utf-8"
    for part in ctype.split(";")[1:]:
        key, _, value = part.strip().partition("=")
        if key.lower() == "charset" and value:
            charset = value.strip("\"'")
    try:
        return body.decode(charset, errors="replace")
    except LookupError:
        return body.decode("utf-8", errors="replace")


def main(argv):
    mode = argv[1] if len(argv) > 1 else ""
    if mode == "page" and len(argv) == 3:
        url, status, ctype, body = fetch(argv[2], 2_000_000, "text/html,application/xhtml+xml;q=0.9,*/*;q=0.5", 6)
        is_image = ctype.lower().startswith("image/")
        return {
            "ok": status < 400,
            "reason": "" if status < 400 else "http",
            "url": url,
            "status": status,
            "type": ctype,
            "body": "" if is_image else head_tags(decode(body, ctype)),
        }
    if mode == "image" and len(argv) == 5:
        out, max_bytes = argv[3], int(argv[4])
        if os.path.getsize(out) > 0 if os.path.exists(out) else False:
            return {"ok": True}
        url, status, ctype, body = fetch(
            argv[2], max_bytes, "image/avif,image/webp,image/png,image/svg+xml,image/*;q=0.8", 8
        )
        if status >= 400 or not body or not ctype.lower().startswith("image/"):
            return {"ok": False, "reason": "http"}
        with open(out + ".part", "wb") as f:
            f.write(body)
        os.replace(out + ".part", out)
        return {"ok": True}
    return {"ok": False, "reason": "usage"}


if __name__ == "__main__":
    try:
        result = main(sys.argv)
    except Refused as e:
        result = {"ok": False, "reason": str(e)}
    except Exception as e:  # keep the shell's parser happy whatever happens
        result = {"ok": False, "reason": "error", "detail": str(e)[:200]}
    print(json.dumps(result))
    sys.exit(0 if result.get("ok") else 1)
