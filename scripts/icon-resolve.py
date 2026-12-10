#!/usr/bin/env python3
"""Resolve freedesktop icon names (arguments, else one per line on stdin) to files.

Prints {"theme": THEME, "icons": {name: path}}; names that resolve to nothing are left out.
With --cache FILE the result is merged into FILE (unless --fresh, or the theme changed), written
atomically, and the merged map is printed.
Lookup: the theme, its Inherits chain, hicolor, then /usr/share/pixmaps. Within a theme a scalable SVG
wins, else the fixed-size icon nearest 48 px. Absolute paths pass through if the file exists.

monoline loads icons from these paths with Image (decoded at display size, not cached) instead of
image://icon, whose QIcon engines keep every parsed SVG alive (~45 MB after a few launcher searches).
"""

import argparse
import configparser
import hashlib
import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
import contextlib

EXTS = (".svg", ".png", ".xpm")
WANT = 48
RASTER_PX = 64


def png_size(path):
    try:
        with open(path, "rb") as f:
            head = f.read(24)
        if head[:8] == b"\x89PNG\r\n\x1a\n":
            return int.from_bytes(head[16:20], "big"), int.from_bytes(head[20:24], "big")
    except OSError:
        pass
    return None


def rasterise(src, dest_dir):
    """A small PNG for src: SVG/XPM and PNGs over 2x RASTER_PX are converted; small PNGs are used as is."""
    size = png_size(src) if src.endswith(".png") else None
    if size and max(size) <= RASTER_PX * 2:
        return src
    try:
        st = os.stat(src)
    except OSError:
        return None
    key = hashlib.sha1(f"{src}:{st.st_mtime_ns}:{RASTER_PX}".encode(), usedforsecurity=False).hexdigest()[:16]
    dest = os.path.join(dest_dir, key + ".png")
    if os.path.isfile(dest):
        return dest
    tmp = dest + ".tmp.png"
    px = str(RASTER_PX)
    if src.endswith(".svg"):
        cmd = ["rsvg-convert", "-w", px, "-h", px, "-a", "-o", tmp, src]
    else:
        cmd = ["magick", src, "-resize", f"{px}x{px}", tmp]
    try:
        subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=10)
        os.replace(tmp, dest)
        return dest
    except (OSError, subprocess.SubprocessError):
        with contextlib.suppress(OSError):
            os.unlink(tmp)
        return None


def data_dirs():
    home = os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")
    dirs = os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"
    return [os.path.expanduser("~/.icons"), os.path.join(home, "icons")] + [
        os.path.join(d, "icons") for d in dirs.split(":") if d
    ]


def current_theme():
    for path, section, key in (
        (os.path.expanduser("~/.config/kdeglobals"), "Icons", "Theme"),
        (os.path.expanduser("~/.config/gtk-3.0/settings.ini"), "Settings", "gtk-icon-theme-name"),
    ):
        cp = configparser.ConfigParser(interpolation=None, strict=False)
        try:
            cp.read(path)
            if cp.has_option(section, key):
                return cp.get(section, key).strip()
        except configparser.Error:
            pass
    return "hicolor"


class Theme:
    def __init__(self, name, roots):
        self.name = name
        self.bases = [os.path.join(r, name) for r in roots if os.path.isdir(os.path.join(r, name))]
        self.inherits = []
        self.dirs = []  # (subdir, size, scalable)
        for base in self.bases:
            index = os.path.join(base, "index.theme")
            if not os.path.isfile(index):
                continue
            cp = configparser.ConfigParser(interpolation=None, strict=False)
            try:
                cp.read(index)
            except configparser.Error:
                break
            if not cp.has_section("Icon Theme"):
                break
            meta = cp["Icon Theme"]
            self.inherits = [t.strip() for t in meta.get("Inherits", "").split(",") if t.strip()]
            for entry in (meta.get("Directories", "") + "," + meta.get("ScaledDirectories", "")).split(","):
                sub = entry.strip()
                if not sub or not cp.has_section(sub):
                    continue
                d = cp[sub]
                try:
                    size = int(d.get("Size", "0"))
                except ValueError:
                    size = 0
                self.dirs.append((sub, size, d.get("Type", "Threshold") == "Scalable"))
            break
        self._listing = {}

    def _files(self, base, sub):
        key = (base, sub)
        if key not in self._listing:
            try:
                self._listing[key] = set(os.listdir(os.path.join(base, sub)))
            except OSError:
                self._listing[key] = set()
        return self._listing[key]

    def lookup(self, name):
        best = None  # (rank, path); lower rank is better
        for base in self.bases:
            for sub, size, scalable in self.dirs:
                files = self._files(base, sub)
                for ext in EXTS:
                    if name + ext not in files:
                        continue
                    if scalable and ext == ".svg":
                        rank = (0, 0)
                    else:
                        rank = (1, abs(size - WANT) * 2 + (1 if size < WANT else 0))
                    if best is None or rank < best[0]:
                        best = (rank, os.path.join(base, sub, name + ext))
        return best[1] if best else None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--theme", default=None)
    ap.add_argument("--cache", default=None)
    ap.add_argument("--fresh", action="store_true")
    ap.add_argument("--raster", default=None, help="convert to small PNGs in this directory")
    ap.add_argument("names", nargs="*")
    args = ap.parse_args()
    theme = args.theme or current_theme()
    roots = data_dirs()
    pixmaps = os.environ.get("MONOLINE_PIXMAPS", "/usr/share/pixmaps")

    chain, seen, queue = [], set(), [theme]
    while queue:
        t = queue.pop(0)
        if t in seen:
            continue
        seen.add(t)
        th = Theme(t, roots)
        chain.append(th)
        queue.extend(th.inherits)
    if "hicolor" not in seen:
        chain.append(Theme("hicolor", roots))

    out = {}
    names = args.names if args.names else (line.strip() for line in sys.stdin)
    for name in names:
        if not name or name in out:
            continue
        if name.startswith("/"):
            if os.path.isfile(name):
                out[name] = name
            continue
        path = next((p for p in (t.lookup(name) for t in chain) if p), None)
        if not path:
            path = next(
                (os.path.join(pixmaps, name + e) for e in EXTS if os.path.isfile(os.path.join(pixmaps, name + e))), None
            )
        if path:
            out[name] = path
    if args.raster:
        os.makedirs(args.raster, exist_ok=True)
        with ThreadPoolExecutor(max_workers=os.cpu_count() or 4) as pool:
            done = dict(zip(out, pool.map(lambda p: rasterise(p, args.raster), out.values()), strict=False))
        out = {n: p for n, p in done.items() if p}
    if args.cache:
        merged = {}
        if not args.fresh:
            try:
                with open(args.cache) as f:
                    old = json.load(f)
                if old.get("theme") == theme:
                    merged = old.get("icons", {})
            except (OSError, ValueError):
                pass
        merged.update(out)
        out = merged
        if args.raster and args.fresh:
            keep = {os.path.basename(p) for p in out.values()}
            for f in os.listdir(args.raster):
                if f not in keep:
                    with contextlib.suppress(OSError):
                        os.unlink(os.path.join(args.raster, f))
        os.makedirs(os.path.dirname(args.cache) or ".", exist_ok=True)
        tmp = args.cache + ".tmp"
        with open(tmp, "w") as f:
            json.dump({"theme": theme, "icons": out}, f)
        os.replace(tmp, args.cache)
    json.dump({"theme": theme, "icons": out}, sys.stdout)


if __name__ == "__main__":
    main()
