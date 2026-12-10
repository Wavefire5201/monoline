# Per bar segment (split at divider columns), the vertical centre of its ink must sit within 1.5 px of
# the bar's centre. Usage: bar-align.py SCREENSHOT CONTENT_TOP CONTENT_HEIGHT. Exit 1 on a miss.
import sys
from PIL import Image

im = Image.open(sys.argv[1]).convert("RGB")
W, H = im.size
top = int(sys.argv[2])
h = int(sys.argv[3])  # bar content rows
px = im.load()
bg = (0x1E, 0x23, 0x26)
div = (0x37, 0x41, 0x45)


def ink(c):
    return sum(abs(a - b) for a, b in zip(c, bg, strict=False)) > 90


cols = [x for x in range(W) if all(px[x, y] == div for y in range(top + 2, top + h - 2))]
edges = [0] + cols + [W]
bad = False
for a, b in zip(edges, edges[1:], strict=False):
    if b - a < 6:
        continue
    rows = [sum(1 for x in range(a + 1, b) if ink(px[x, y])) for y in range(top, top + h)]
    tot = sum(rows)
    if tot < 10:
        continue
    first = next(i for i, r in enumerate(rows) if r)
    last = max(i for i, r in enumerate(rows) if r)
    c = sum(i * r for i, r in enumerate(rows)) / tot
    ok = abs(c - (h - 1) / 2) <= 1.5
    bad = bad or not ok
    print(
        f"{'ok ' if ok else 'BAD'} x {a:4}-{b:4}  ink rows {first:2}-{last:2}  centroid {c:5.1f}"
        f"  (bar centre {(h - 1) / 2:.1f})"
    )
sys.exit(1 if bad else 0)
