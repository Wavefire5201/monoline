import QtQuick
import Quickshell
import Quickshell.Io
import qs.Services
import "../Helpers/Fuzzy.js" as Fuzzy
import "../Helpers/LinkMeta.js" as LinkMeta

// Clipboard history from cliphist (honours CLIPHIST_DB_PATH). Text rows show cliphist's preview
// (newlines collapsed), images get a thumbnail in <cacheDir>/clip/<id>.png, and a row that is a single
// safe http(s) URL becomes a link card once LinkPreview has fetched it. Enter copies with wl-copy.
Scope {
  id: root
  property var entries: []  // [{id, text, image: {fmt, size, w, h}|null, url}]
  property var thumbs: ({})  // id -> file:// url
  readonly property string thumbDir: Settings.cacheDir + "/clip"
  signal changed()
  readonly property int prefetch: 12

  function preview(x): void { if (x.url && !LinkMeta.skipReason(x.url)) LinkPreview.request(x.url); }

  function refresh(): void { if (!list.running) list.running = true; }

  function query(q: string, limit: int): var {
    const out = [], ql = q.toLowerCase();
    for (const x of root.entries) {
      const s = q ? Fuzzy.score(ql, root.hay(x), true) : 0;
      if (s === null) continue;
      out.push({ x, s });
    }
    if (q) out.sort((a, b) => b.s - a.s);  // stable: ties stay newest first
    const top = out.slice(0, limit);
    top.slice(0, root.prefetch).forEach(({ x }) => root.preview(x));
    return top.map(({ x }) => root.item(x));
  }

  // Lowercased search text, built once per entry (and again for a link once its card lands): the JS
  // heap keeps whatever size per-keystroke garbage pushes it to.
  function hay(x): string {
    const card = x.url ? LinkPreview.get(x.url) : null;
    if (x.hay === undefined || (card && x.hayCard !== card)) {
      x.hay = (x.image ? `image ${x.image.fmt} ${x.image.w}x${x.image.h}`
                       : [x.text, card?.title, card?.siteName].filter(Boolean).join(" ")).toLowerCase();
      x.hayCard = card;
    }
    return x.hay;
  }

  function item(x): var {
    const id = "clip:" + x.id;
    const copy = { id: id + ":copy", title: "copy", run: () => root.copy(x.id) };
    const del = { id: id + ":delete", title: "delete from history", run: () => root.remove(x) };
    if (x.image) {
      const thumb = root.thumbs[x.id] ?? "";
      return {
        id, section: "clip", kind: "image", icon: "", glyph: "▣", image: thumb,
        title: `image ${x.image.w}×${x.image.h}`,
        sub: `${x.image.fmt} · ${x.image.size}`,
        preview: { title: `image ${x.image.w}×${x.image.h}`, sub: `${x.image.fmt} · ${x.image.size}`, image: thumb },
        run: copy.run, actions: [copy, del],
      };
    }
    if (x.url) {
      const card = LinkPreview.get(x.url);
      const ok = card && !card.failed;
      const site = ok ? card.siteName : LinkMeta.hostOf(x.url).replace(/^www\./, "");
      const open = { id: id + ":open", title: "open in browser", run: () => Quickshell.execDetached(["xdg-open", x.url]) };
      return {
        id, section: "clip", kind: "link", icon: ok ? (card.faviconPath ?? "") : "", glyph: "↗",
        image: ok ? (card.imagePath ?? "") : "",
        title: ok && card.title ? card.title : x.url,
        sub: ok ? [site, card.description].filter(Boolean).join(" · ") : site,
        preview: {
          title: ok && card.title ? card.title : site,
          sub: x.url,
          image: ok ? (card.imagePath ?? "") : "",
          text: ok ? card.description : (card?.reason ? `no preview: ${card.reason} link` : ""),
        },
        run: copy.run, actions: [copy, open, del],
      };
    }
    return {
      id, section: "clip", kind: "clip", icon: "", glyph: "⎘", image: "",
      title: x.text, sub: `${x.text.length} chars`,
      preview: { title: "text", sub: `${x.text.length} chars`, text: x.text },
      run: copy.run, actions: [copy, del],
    };
  }

  function copy(id: string): void {
    Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", id]);
  }

  function remove(x): void {
    Quickshell.execDetached(["sh", "-c", 'printf "%s\\t%s\\n" "$1" "$2" | cliphist delete; rm -f "$3"', "sh", x.id, x.raw, `${root.thumbDir}/${x.id}.png`]);
    root.entries = root.entries.filter(e => e.id !== x.id);
    root.changed();
  }

  Process {
    id: list
    command: ["cliphist", "-preview-width", "600", "list"]
    stdout: StdioCollector {
      onStreamFinished: {
        const out = [];
        for (const line of text.split("\n")) {
          const tab = line.indexOf("\t");
          if (tab < 0) continue;
          const id = line.slice(0, tab), raw = line.slice(tab + 1);
          const m = raw.match(/^\[\[ binary data (.+?) (\w+) (\d+)x(\d+) \]\]$/);
          const url = m ? null : LinkMeta.singleUrl(raw);
          out.push({ id, raw, text: raw, image: m ? { size: m[1], fmt: m[2], w: +m[3], h: +m[4] } : null, url });
        }
        root.entries = out;
        // Cards for the newest links only; older ones are fetched when a search shows them.
        out.filter(x => x.url).slice(0, root.prefetch).forEach(x => root.preview(x));
        root.makeThumbs(out.filter(x => x.image).slice(0, 40).map(x => x.id));
        root.prune(out.filter(x => x.image).map(x => x.id));
        root.changed();
      }
    }
  }

  // Thumbnails of entries no longer in cliphist (deleted, wiped) go too: they may be private screenshots.
  function prune(keep: var): void {
    Quickshell.execDetached(["sh", "-c",
      'd=$1; shift; [ -d "$d" ] || exit 0; for f in "$d"/*.png; do [ -e "$f" ] || continue; id=${f##*/}; id=${id%.png}; case " $* " in *" $id "*) ;; *) rm -f "$f";; esac; done',
      "sh", root.thumbDir].concat(keep));
  }

  // Thumbnails for image entries we haven't seen, 480 px wide at most.
  function makeThumbs(ids: var): void {
    const todo = ids.filter(id => !(id in root.thumbs));
    if (todo.length === 0 || thumbProc.running) return;
    thumbProc.ids = todo;
    thumbProc.command = ["sh", "-c",
      'd=$1; shift; mkdir -p "$d"; for id; do [ -s "$d/$id.png" ] || cliphist decode "$id" | magick - -thumbnail "480x270>" "$d/$id.png" 2>/dev/null; [ -s "$d/$id.png" ] && echo "$id"; done',
      "sh", root.thumbDir].concat(todo);
    thumbProc.running = true;
  }

  Process {
    id: thumbProc
    property var ids: []
    stdout: StdioCollector {
      onStreamFinished: {
        const t = Object.assign({}, root.thumbs);
        for (const id of thumbProc.ids) t[id] = "";
        for (const id of text.split("\n").filter(Boolean)) t[id] = `file://${root.thumbDir}/${id}.png`;
        root.thumbs = t;
        root.changed();
      }
    }
  }
}
