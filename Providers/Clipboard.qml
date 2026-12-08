import QtQuick
import Quickshell
import Quickshell.Io
import qs.Services
import "../Helpers/Fuzzy.js" as Fuzzy
import "../Helpers/LinkMeta.js" as LinkMeta
import "../Helpers/Fmt.js" as Fmt

// Clipboard history from cliphist (honours CLIPHIST_DB_PATH). Text rows show cliphist's preview
// (newlines collapsed), images get a thumbnail in <cacheDir>/clip/<id>.png, and a row that is a single
// safe http(s) URL becomes a link card once LinkPreview has fetched it. Enter copies with wl-copy.
// Copies recorded through scripts/clip-store also carry when, from which app, and text counts
// (<stateDir>/clip-meta.tsv). The selected entry is decoded in full for the preview: its text with line
// breaks, or the whole image (<cacheDir>/clip/<id>.full.png).
Scope {
  id: root
  property var entries: []  // [{id, text, image: {fmt, size, w, h}|null, url}]
  property var thumbs: ({})  // id -> file:// url
  property var meta: ({})    // id -> {t, app, chars, words, lines} from scripts/clip-store
  property var details: ({}) // id -> {text} | {full: file:// url}
  readonly property string metaPath: Settings.stateDir + "/clip-meta.tsv"
  readonly property string thumbDir: Settings.cacheDir + "/clip"
  signal changed()
  readonly property int prefetch: 12

  function preview(x): void { if (x.url && !LinkMeta.skipReason(x.url)) LinkPreview.request(x.url); }

  function refresh(): void { if (!list.running) list.running = true; }

  // Rescore only the hits of the longest searched prefix, unless entries or link cards changed since.
  readonly property var narrow: Fuzzy.narrow()
  property int gen: 0
  onEntriesChanged: gen++
  Connections { target: LinkPreview; function onRevisionChanged() { root.gen++; } }
  function query(q: string, limit: int): var {
    const out = [], hits = [], ql = q.toLowerCase(), qm = Fuzzy.qmask(ql);
    const pool = Fuzzy.pool(root.narrow, ql, root.entries, root.gen);
    for (const x of pool) {
      const s = q ? Fuzzy.scoreP(ql, root.hay(x), qm) : 0;
      if (s === null) continue;
      hits.push(x);
      out.push({ x, s });
    }
    Fuzzy.keep(root.narrow, ql, hits);
    if (q) out.sort((a, b) => b.s - a.s);  // stable: ties stay newest first
    const top = out.slice(0, limit);
    top.slice(0, root.prefetch).forEach(({ x }) => root.preview(x));
    return top.map(({ x }) => root.cached(x));
  }

  // Prepared search text (Fuzzy.prep, first 400 chars), built once per entry (and again for a link once
  // its card lands): the JS heap keeps whatever size per-keystroke garbage pushes it to.
  function hay(x): var {
    const card = x.url ? LinkPreview.get(x.url) : null;
    if (x.hay === undefined || (card && x.hayCard !== card)) {
      x.hay = Fuzzy.prep(x.image ? `image ${x.image.fmt} ${x.image.w}x${x.image.h}`
                                 : [card?.title, card?.siteName, x.text].filter(Boolean).join(" "), false, 400);
      x.hayCard = card;
    }
    return x.hay;
  }

  // "key value" rows for the preview: where and when it was copied, then what it is.
  function rows(x, what: var): var {
    const m = root.meta[x.id], r = [];
    if (m?.app) r.push(["source", m.app]);
    if (m?.t) r.push(["copied", Fmt.when(m.t, Date.now())]);
    return r.concat(what);
  }

  // Row objects are reused across keystrokes. What changes one entry (its thumbnail or full decode)
  // marks just that entry stale; a link's row is rebuilt when any card lands. A list reload makes new
  // entries, so metadata is always fresh.
  function stale(id: string): void { const x = root.entries.find(e => e.id === id); if (x) x.item = null; }
  function cached(x): var {
    const rev = x.url ? LinkPreview.revision : 0;
    if (!x.item || x.cardRev !== rev) { x.item = root.item(x); x.cardRev = rev; }
    return x.item;
  }

  function item(x): var {
    const id = "clip:" + x.id;
    const d = root.details[x.id];
    const copy = { id: id + ":copy", title: "copy", run: () => root.copy(x.id) };
    const del = { id: id + ":delete", title: "delete from history", run: () => root.remove(x) };
    if (x.image) {
      const thumb = root.thumbs[x.id] ?? "";
      const edit = { id: id + ":edit", title: "edit in satty (copies the result)", run: () => root.edit(x.id) };
      return {
        id, clipId: x.id, section: "clip", kind: "image", icon: "", glyph: "▣", image: thumb,
        title: `image ${x.image.w}×${x.image.h}`,
        sub: `${x.image.fmt} · ${x.image.size}`,
        preview: { kind: "image", title: `image ${x.image.w}×${x.image.h}`, sub: `${x.image.fmt} · ${x.image.size}`,
                   image: d?.full ?? thumb, imageW: x.image.w, imageH: x.image.h,
                   rows: root.rows(x, [["type", `image (${x.image.fmt})`], ["dimensions", `${x.image.w}×${x.image.h}`], ["size", x.image.size]]) },
        run: copy.run, actions: [copy, edit, del],
      };
    }
    if (x.url) {
      const card = LinkPreview.get(x.url);
      const ok = card && !card.failed;
      const site = ok ? card.siteName : LinkMeta.hostOf(x.url).replace(/^www\./, "");
      const open = { id: id + ":open", title: "open in browser", run: () => Quickshell.execDetached(["xdg-open", x.url]) };
      return {
        id, clipId: x.id, section: "clip", kind: "link", icon: ok ? (card.faviconPath ?? "") : "", glyph: "↗",
        image: ok ? (card.imagePath ?? "") : "",
        title: ok && card.title ? card.title : x.url,
        sub: ok ? [site, card.description].filter(Boolean).join(" · ") : site,
        preview: {
          kind: "link",
          title: ok && card.title ? card.title : site,
          sub: x.url,
          image: ok ? (card.imagePath ?? "") : "",
          text: ok ? card.description : (card?.reason ? `no preview: ${card.reason} link` : ""),
          rows: root.rows(x, [["site", site], ["url", x.url]]),
        },
        run: copy.run, actions: [copy, open, del],
      };
    }
    const m = root.meta[x.id];
    const counts = m?.chars >= 0 ? [["chars", m.chars], ["words", m.words], ["lines", m.lines]] : [];
    return {
      id, clipId: x.id, section: "clip", kind: "clip", icon: "", glyph: "⎘", image: "",
      title: x.text, sub: m?.chars >= 0 ? `${m.chars} chars` : `${x.text.length} chars`,
      preview: { kind: "text", title: "text", sub: m?.app ? `from ${m.app}` : "", text: d?.text ?? x.text,
                 rows: root.rows(x, [["type", "text"]].concat(counts)) },
      run: copy.run, actions: [copy, del],
    };
  }

  // Decode the selected entry in full (once): text up to 8 KB with its line breaks, or the whole image.
  function detail(id: string): void {
    const x = root.entries.find(e => e.id === id);
    if (!x || root.details[id] || x.url) return;
    detailProc.running = false;
    detailProc.entry = id;
    detailProc.isImage = !!x.image;
    detailProc.command = x.image
      ? ["sh", "-c", 'mkdir -p "$1"; f="$1/$2.full.png"; [ -s "$f" ] || cliphist decode "$2" | magick - "png:$f"; [ -s "$f" ] && echo ok', "sh", root.thumbDir, id]
      : ["sh", "-c", 'cliphist decode "$1" | head -c 8192', "sh", id];
    detailProc.running = true;
  }

  Process {
    id: detailProc
    property string entry
    property bool isImage
    stdout: StdioCollector {
      onStreamFinished: {
        const d = Object.assign({}, root.details);
        d[detailProc.entry] = detailProc.isImage
          ? { full: text.trim() === "ok" ? `file://${root.thumbDir}/${detailProc.entry}.full.png` : "" }
          : { text };
        root.details = d;
        root.stale(detailProc.entry);
        root.changed();
      }
    }
  }

  // satty on a decoded copy; its Enter/copy puts the edited image on the clipboard (a new entry).
  function edit(id: string): void {
    Quickshell.execDetached(["sh", "-c",
      'f=$(mktemp --suffix=.png) || exit 1; cliphist decode "$1" > "$f" && satty --filename "$f" --copy-command wl-copy --actions-on-enter save-to-clipboard --early-exit; rm -f "$f"',
      "sh", id]);
  }

  function copy(id: string): void {
    Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", id]);
  }

  function remove(x): void {
    Quickshell.execDetached(["sh", "-c", 'printf "%s\\t%s\\n" "$1" "$2" | cliphist delete; rm -f "$3" "$4"', "sh", x.id, x.raw, `${root.thumbDir}/${x.id}.png`, `${root.thumbDir}/${x.id}.full.png`]);
    root.entries = root.entries.filter(e => e.id !== x.id);
    root.changed();
  }

  Process {
    id: list
    command: ["sh", "-c", 'cliphist -preview-width 600 list; printf "\\036\\n"; cat "$1" 2>/dev/null', "sh", root.metaPath]
    stdout: StdioCollector {
      onStreamFinished: {
        const sep = text.indexOf("\x1e\n");
        const listText = sep < 0 ? text : text.slice(0, sep);
        const meta = {};
        if (sep >= 0) for (const line of text.slice(sep + 2).split("\n")) {
          const f = line.split("\t");
          if (f.length < 6) continue;
          const n = v => v === "-" ? -1 : +v;
          meta[f[0]] = { t: +f[1], app: f[2] === "-" ? "" : f[2], chars: n(f[3]), words: n(f[4]), lines: n(f[5]) };
        }
        root.meta = meta;
        root.details = {};  // ids are reused after deletes; decode again on demand
        const out = [];
        for (const line of listText.split("\n")) {
          const tab = line.indexOf("\t");
          if (tab < 0) continue;
          const id = line.slice(0, tab), raw = line.slice(tab + 1);
          const m = raw.match(/^\[\[ binary data (.+?) (\w+) (\d+)x(\d+) \]\]$/);
          const url = m ? null : LinkMeta.singleUrl(raw);
          out.push({ id, raw, text: raw, image: m ? { size: m[1], fmt: m[2], w: +m[3], h: +m[4] } : null, url });
        }
        // Prepare search text now, while the list lands at open, not on the first keystroke.
        for (const x of out) root.hay(x);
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
      'd=$1; shift; [ -d "$d" ] || exit 0; for f in "$d"/*.png; do [ -e "$f" ] || continue; id=${f##*/}; id=${id%%.*}; case " $* " in *" $id "*) ;; *) rm -f "$f";; esac; done',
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
        for (const id of thumbProc.ids) root.stale(id);
        root.changed();
      }
    }
  }
}
