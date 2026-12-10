pragma ComponentBehavior: Bound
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
  signal removed()  // an entry went: the launcher redraws now instead of with the batched refresh
  signal listed()   // the order changed (a fresh list, an entry used): redraw now, not batched
  readonly property int prefetch: 12

  function preview(x): void { if (x.url && !LinkMeta.skipReason(x.url)) LinkPreview.request(x.url); }

  function refresh(): void { if (!list.running) list.running = true; else again = true; }
  property bool again: false  // a refresh asked for while one runs: list once more when it lands
  // Pasted or copied: it goes to the top now, as cliphist will put it once the wl-paste hook stores it.
  function used(x): void {
    // By id: a list that landed since the launcher drew the row holds a new object for it.
    const cur = root.entries.find(e => e.id === x.id);
    if (!cur || cur.pinned || root.entries.find(e => !e.pinned) === cur) return;
    const rest = root.entries.filter(e => e !== cur);
    root.entries = rest.filter(e => e.pinned).concat([cur], rest.filter(e => !e.pinned));
    root.listed();
  }
  // clip-store appends a line per copy: list again, so the next open is already current.
  FileView { path: root.metaPath; watchChanges: true; printErrors: false; onFileChanged: root.refresh() }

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
    if (x.pinned) r.push(["pinned", Fmt.when(x.pinned.at, Date.now())]);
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

  // Shell source of an entry's bytes: a pin's backup file (the same bytes, and it can't vanish), else cliphist.
  function fileOf(x): string { return x.file || (x.pinned ? `${root.pinDir}/${x.pinned.file}` : ""); }
  function src(x): var { return root.fileOf(x) ? ['cat "$1"', root.fileOf(x)] : ['cliphist decode "$1"', x.id]; }
  function sh(x, tail: string, extra: var): void {
    const [cmd, arg] = root.src(x);
    Quickshell.execDetached(["sh", "-c", `${cmd} ${tail}`, "sh", arg].concat(extra ?? []));
  }
  function notify(title: string, body: string): void { Quickshell.execDetached(["notify-send", "-a", "monoline", title, body]); }
  function tilde(path: string): string { const h = Quickshell.env("HOME"); return path.startsWith(h + "/") ? "~" + path.slice(h.length) : path; }
  function stamp(): string { return new Date().toISOString().slice(0, 19).replace(/[-:]/g, "").replace("T", "-"); }

  // Actions per kind. key: the shortcut that runs it from the list (↵ is the row's own run); keep: stays
  // open (the list changes under it).
  function item(x): var {
    const id = "clip:" + x.id;
    const d = root.details[x.id];
    const a = (name, title, key, run, keep) => ({ id: `${id}:${name}`, title, key, run, keep: !!keep });
    const paste = a("paste", "paste", "↵", () => { root.fileOf(x) ? Paste.file(root.fileOf(x)) : Paste.clip(x.id); root.used(x); });
    const copy = a("copy", "copy", "⇧↵", () => { root.copy(x); root.used(x); });
    const pin = a("pin", x.pinned ? "unpin" : "pin to the top", "^s", () => root.togglePin(x), true);
    const del = a("delete", "delete from history", "^x", () => root.remove(x), true);
    const pinned = x.pinned ? { badge: "pinned" } : {};
    if (x.image) {
      const thumb = root.thumbs[x.id] ?? "";
      return Object.assign({
        id, clipId: x.id, section: "clip", kind: "image", icon: "", glyph: "▣", image: thumb,
        title: `image ${x.image.w}×${x.image.h}`,
        sub: `${x.image.fmt} · ${x.image.size}`,
        preview: { kind: "image", title: `image ${x.image.w}×${x.image.h}`, sub: `${x.image.fmt} · ${x.image.size}`,
                   image: d?.full ?? thumb, imageW: x.image.w, imageH: x.image.h,
                   rows: root.rows(x, [["type", `image (${x.image.fmt})`], ["dimensions", `${x.image.w}×${x.image.h}`], ["size", x.image.size]]) },
        run: paste.run,
        actions: [paste, copy].concat(Tools.has("satty") ? [
          a("edit", "edit in satty (copies the result)", "^e", () => root.sh(x, '> "$2" && satty --filename "$2" --copy-command wl-copy --actions-on-enter save-to-clipboard --early-exit; rm -f "$2"', [`${root.thumbDir}/edit-${Date.now()}.png`]))] : []).concat([
          // imv if installed, else the desktop's default viewer (the file stays: xdg-open returns at once).
          a("view", Tools.has("imv") ? "open in imv" : "open in image viewer", "^o", () => Tools.has("imv")
            ? root.sh(x, '> "$2" && imv "$2"; rm -f "$2"', [`${root.thumbDir}/view-${Date.now()}.png`])
            : root.sh(x, '> "$2" && xdg-open "$2"', [`${root.thumbDir}/view-${Date.now()}.png`])),
          a("save", `save to ${root.tilde(Tools.pictures)}`, "^w", () => {
            const f = `${Tools.pictures}/clip-${root.stamp()}.png`;
            root.sh(x, '| magick - "png:$2" && notify-send -a monoline "saved" "$2"', [f]);
          })]).concat(Tools.has("tesseract") ? [
          a("ocr", "copy the text in it (OCR)", "^r", () => root.sh(x, '| tesseract - - 2>/dev/null | sed "/^\\s*$/d" | wl-copy && notify-send -a monoline "copied the text" "from the image"'))] : []).concat([
          pin, del]),
      }, pinned);
    }
    if (x.url) {
      const card = LinkPreview.get(x.url);
      const ok = card && !card.failed;
      const site = ok ? card.siteName : LinkMeta.hostOf(x.url).replace(/^www\./, "");
      const title = ok && card.title ? card.title : "";
      const wl = t => () => Quickshell.execDetached(["wl-copy", "--", t]);
      return Object.assign({
        id, clipId: x.id, section: "clip", kind: "link", icon: ok ? (card.faviconPath ?? "") : "", glyph: "↗",
        image: ok ? (card.imagePath ?? "") : "",
        title: title || x.url,
        sub: ok ? [site, card.description].filter(Boolean).join(" · ") : site,
        preview: {
          kind: "link",
          title: title || site,
          sub: x.url,
          image: ok ? (card.imagePath ?? "") : "",
          text: ok ? card.description : (card?.reason ? `no preview: ${card.reason} link` : ""),
          rows: root.rows(x, [["site", site], ["url", x.url]]),
        },
        run: paste.run,
        actions: [paste, copy,
          a("open", "open in browser", "^o", () => Quickshell.execDetached(["xdg-open", x.url])),
          a("md", "copy as markdown link", "^m", wl(`[${title || site}](${x.url})`)),
        ].concat(title ? [a("title", "copy the page title", "^t", wl(title))] : []).concat([pin, del]),
      }, pinned);
    }
    const m = root.meta[x.id];
    const counts = m?.chars >= 0 ? [["chars", m.chars], ["words", m.words], ["lines", m.lines]] : [];
    const fromApp = m?.app ? [a("delapp", `delete everything copied from ${m.app}`, "^⇧x", () => root.removeFrom(m.app), true)] : [];
    return Object.assign({
      id, clipId: x.id, section: "clip", kind: "clip", icon: "", glyph: "⎘", image: "",
      title: x.text, sub: m?.chars >= 0 ? `${m.chars} chars` : `${x.text.length} chars`,
      preview: { kind: "text", title: "text", sub: m?.app ? `from ${m.app}` : "", text: d?.text ?? x.text,
                 rows: root.rows(x, [["type", "text"]].concat(counts)) },
      run: paste.run,
      actions: [paste, copy,
        a("editor", "open in editor", "^e", () => {
          const f = `${root.thumbDir}/edit-${Date.now()}.txt`;
          // $EDITOR in $TERMINAL (kitty if unset); with neither, the desktop's default app for text.
          root.sh(x, '> "$2" && t=${TERMINAL:-kitty} && if command -v "$t" >/dev/null; then "$t" -e ${EDITOR:-vi} "$2"; else xdg-open "$2"; fi', [f]);
        }),
        a("save", `save to ${root.tilde(Tools.downloads)}`, "^w", () => root.sh(x, '> "$2" && notify-send -a monoline "saved" "$2"', [`${Tools.downloads}/clip-${root.stamp()}.txt`])),
        pin, del].concat(fromApp),
    }, pinned);
  }

  // Decode the selected entry in full (once): text up to 8 KB with its line breaks, or the whole image.
  function detail(id: string): void {
    const x = root.entries.find(e => e.id === id);
    if (!x || root.details[id] || x.url) return;
    if (x.file && x.image) { root.details = Object.assign({}, root.details, { [id]: { full: "file://" + x.file } }); root.stale(id); root.changed(); return; }
    detailProc.running = false;
    detailProc.entry = id;
    detailProc.isImage = !!x.image;
    detailProc.command = x.image
      ? ["sh", "-c", 'mkdir -p "$1"; f="$1/$2.full.png"; [ -s "$f" ] || cliphist decode "$2" | magick - "png:$f"; [ -s "$f" ] && echo ok', "sh", root.thumbDir, id]
      : ["sh", "-c", `${root.src(x)[0]} | head -c 8192`, "sh", root.src(x)[1]];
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

  function copy(x): void { root.sh(x, "| wl-copy"); }

  // Pins: kept first, and backed up (<stateDir>/pins/) so cliphist dropping or re-adding the entry loses
  // nothing. Matched to entries by cliphist's preview line.
  readonly property string pinDir: Settings.stateDir + "/pins"
  property var pins: []  // [{key, file, at}], first pinned first
  function loadPins(): void { try { root.pins = JSON.parse(pinIndex.text() || "[]"); } catch (e) { root.pins = []; } }
  function savePins(): void { pinIndex.setText(JSON.stringify(root.pins)); }
  function togglePin(x): void {
    if (x.pinned) {
      Quickshell.execDetached(["rm", "-f", `${root.pinDir}/${x.pinned.file}`]);
      root.pins = root.pins.filter(p => p.key !== x.raw);
    } else {
      const file = `${Date.now()}.bin`;
      root.sh(x, '> "$2.tmp" && mv "$2.tmp" "$2"', [`${root.pinDir}/${file}`]);
      root.pins = [{ key: x.raw, file, at: Math.floor(Date.now() / 1000) }].concat(root.pins);
    }
    root.savePins();
    root.refresh();
  }
  FileView {
    id: pinIndex
    path: root.pinDir + "/pins.json"
    blockLoading: true
    printErrors: false
  }
  Component.onCompleted: { Quickshell.execDetached(["mkdir", "-p", root.pinDir]); root.loadPins(); }

  // Deleted lately: a list read started before the delete must not bring the entry back.
  property var gone: ({})

  function removeFrom(app: string): void {
    for (const x of root.entries.filter(e => !e.file && root.meta[e.id]?.app === app)) root.remove(x);
  }

  function remove(x): void {
    if (x.pinned) {
      Quickshell.execDetached(["rm", "-f", `${root.pinDir}/${x.pinned.file}`]);
      root.pins = root.pins.filter(p => p.key !== x.raw);
      root.savePins();
    }
    if (x.file) { root.entries = root.entries.filter(e => e.id !== x.id); root.removed(); root.changed(); return; }
    root.gone[x.id + "\t" + x.raw] = Date.now();
    Quickshell.execDetached(["sh", "-c", 'printf "%s\\t%s\\n" "$1" "$2" | cliphist delete; rm -f "$3" "$4"', "sh", x.id, x.raw, `${root.thumbDir}/${x.id}.png`, `${root.thumbDir}/${x.id}.full.png`]);
    root.entries = root.entries.filter(e => e.id !== x.id);
    root.removed();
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
          if (Date.now() - (root.gone[line] ?? 0) < 5000) continue;
          const m = raw.match(/^\[\[ binary data (.+?) (\w+) (\d+)x(\d+) \]\]$/);
          const url = m ? null : LinkMeta.singleUrl(raw);
          out.push({ id, raw, text: raw, image: m ? { size: m[1], fmt: m[2], w: +m[3], h: +m[4] } : null, url });
        }
        // Pins first, in pin order; a pin cliphist no longer has comes from its backup file.
        const first = [];
        for (const p of root.pins) {
          let x = out.find(e => e.raw === p.key && !e.pinned);
          if (!x) {
            const m = p.key.match(/^\[\[ binary data (.+?) (\w+) (\d+)x(\d+) \]\]$/);
            x = { id: `pin-${p.file.replace(/\W/g, "")}`, raw: p.key, text: p.key, file: `${root.pinDir}/${p.file}`,
                  image: m ? { size: m[1], fmt: m[2], w: +m[3], h: +m[4] } : null, url: m ? null : LinkMeta.singleUrl(p.key) };
            if (x.image) root.thumbs[x.id] = "file://" + x.file;
          }
          x.pinned = p;
          first.push(x);
        }
        const all = first.concat(out.filter(e => !e.pinned));
        // Prepare search text now, while the list lands at open, not on the first keystroke.
        for (const x of all) root.hay(x);
        root.entries = all;
        // Cards for the newest links only; older ones are fetched when a search shows them.
        out.filter(x => x.url).slice(0, root.prefetch).forEach(x => root.preview(x));
        root.makeThumbs(out.filter(x => x.image).slice(0, 40).map(x => x.id));
        root.prune(out.filter(x => x.image).map(x => x.id));
        root.listed();
        root.changed();
        if (root.again) { root.again = false; root.refresh(); }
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
