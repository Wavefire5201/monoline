pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Services
import "../Helpers/Fuzzy.js" as Fuzzy
import "../Helpers/LinkMeta.js" as LinkMeta
import "../Helpers/ClipQuery.js" as ClipQuery
import "../Helpers/Fmt.js" as Fmt

// Clipboard history from monoline's SQLite store (<stateDir>/clipboard.db: scripts/clip-db, filled by the
// scripts/clip-store hook). The newest `window` entries are kept here and fzf-matched on each keystroke;
// a search also asks SQLite for matches anywhere in the full text of every entry, which join the list when
// they land. Filters: type:text|link|color|file|image, app:<class> (ClipQuery). Text rows show a one-line
// preview, images a thumbnail in <cacheDir>/clip/<id>.png, and a row that is a single safe http(s) URL
// becomes a link card once LinkPreview has fetched it. Enter pastes (Paste), ⇧↵ only copies. The selected
// entry is decoded in full for the preview: its text with line breaks, or the whole image.
Scope {
  id: root
  property var entries: []  // the newest entries, pins first: see entry()
  property int total: 0     // entries in the whole history
  property var byId: ({})   // id -> entry, for entries listed or found by a search
  property var thumbs: ({})  // id -> file:// url
  property var details: ({}) // id -> {text} | {full: file:// url}
  readonly property string dbPath: Settings.stateDir + "/clipboard.db"
  readonly property string thumbDir: Settings.cacheDir + "/clip"
  readonly property string clipDb: Qt.resolvedUrl("../scripts/clip-db").toString().replace("file://", "")
  // A shell command writing entry $1's bytes to stdout.
  readonly property string getCmd: `python3 -I '${root.clipDb.replace(/'/g, "'\\''")}' get "$1"`
  readonly property int window: 500
  signal changed()
  signal removed()  // an entry went: the launcher redraws now instead of with the batched refresh
  signal listed()   // the order changed (a fresh list, an entry used, search hits): redraw now, not batched
  readonly property int prefetch: 12

  function preview(x): void { if (x.url && !LinkMeta.skipReason(x.url)) LinkPreview.request(x.url); }

  // A row of ClipQuery's SQL as an entry, reusing the one already made for that id (its caches).
  function entry(r): var {
    const id = String(r.id);
    if (root.byId[id]) return root.byId[id];
    const image = r.mime.startsWith("image/") ? { fmt: r.mime.slice(6), size: ClipQuery.size(r.bytes), w: r.w ?? 0, h: r.h ?? 0 } : null;
    const x = {
      id, text: r.preview, kind: r.kind, app: r.app, image, url: image ? null : LinkMeta.singleUrl(r.preview),
      m: { t: r.last_at / 1000, app: r.app, chars: r.chars ?? -1, words: r.words ?? -1, lines: r.lines ?? -1 },
      pinned: r.pinned_at ? { at: r.pinned_at / 1000 } : null,
    };
    root.byId[id] = x;
    return x;
  }

  function refresh(): void { if (!list.running) list.running = true; else again = true; }
  property bool again: false  // a refresh asked for while one runs: list once more when it lands
  // Pasted or copied: it goes to the top now, as the store will put it once the wl-paste hook has it.
  function used(x): void {
    const cur = root.byId[x.id] ?? x;
    if (cur.pinned || root.entries.find(e => !e.pinned) === cur) return;
    const rest = root.entries.filter(e => e !== cur);
    root.entries = rest.filter(e => e.pinned).concat([cur], rest.filter(e => !e.pinned));
    root.listed();
  }
  // Every change to the store rewrites the stamp: list again, so the next open is already current.
  // Watched only once `init` has made it.
  property bool ready: false
  FileView { path: root.ready ? Settings.stateDir + "/clipboard.stamp" : ""; watchChanges: true; printErrors: false; onFileChanged: root.refresh() }

  // Rescore only the hits of the longest searched prefix, unless entries or link cards changed since.
  readonly property var narrow: Fuzzy.narrow()
  property int gen: 0
  onEntriesChanged: gen++
  Connections { target: LinkPreview; function onRevisionChanged() { root.gen++; } }
  // full: also search the whole history (clipboard mode); the run mode's few hits come from memory.
  function query(q: string, limit: int, full: bool): var {
    const p = ClipQuery.parse(q), ql = p.text, qm = Fuzzy.qmask(ql), filtered = ClipQuery.filtered(p);
    const out = [], hits = [], seen = {};
    const pool = filtered ? root.entries.filter(x => ClipQuery.matches(p, x)) : Fuzzy.pool(root.narrow, ql, root.entries, root.gen);
    for (const x of pool) {
      const s = ql ? Fuzzy.scoreP(ql, root.hay(x), qm) : 0;
      if (s === null) continue;
      hits.push(x);
      out.push({ x, s });
      seen[x.id] = true;
    }
    if (!filtered) Fuzzy.keep(root.narrow, ql, hits);
    // Matches past the preview or older than the window: after the rest, newest first.
    if (full && (ql || filtered)) {
      root.ask(q);
      if (root.deep.q === q) for (const x of root.deep.items) {
        if (seen[x.id] || root.gone[x.id]) continue;
        const s = ql ? Fuzzy.scoreP(ql, root.hay(x), qm) : 0;
        out.push({ x, s: s ?? -1 });
        seen[x.id] = true;
      }
    }
    if (ql) out.sort((a, b) => b.s - a.s);  // stable: ties stay newest first
    const top = out.slice(0, limit);
    top.slice(0, root.prefetch).forEach(({ x }) => root.preview(x));
    root.makeThumbs(top.filter(({ x }) => x.image).slice(0, root.prefetch).map(({ x }) => x.id));
    return top.map(({ x }) => root.cached(x));
  }

  // The whole-history search, a moment after the last keystroke.
  property var deep: ({ q: "", items: [] })
  property string asked: ""
  function ask(q: string): void {
    if (q === root.asked) return;
    root.asked = q;
    deepWait.restart();
  }
  Timer {
    id: deepWait
    interval: 40
    onTriggered: {
      deepProc.running = false;
      deepProc.q = root.asked;
      deepProc.command = ["sh", "-c", '[ -f "$1" ] || exit 0; exec sqlite3 -cmd ".timeout 2000" -json "$1" "$2"', "sh", root.dbPath,
                          ClipQuery.search(ClipQuery.parse(root.asked), 300)];
      deepProc.running = true;
    }
  }
  Process {
    id: deepProc
    property string q
    stdout: StdioCollector {
      onStreamFinished: {
        if (deepProc.q !== root.asked) return;
        let rows = [];
        try { rows = JSON.parse(text || "[]"); } catch (e) { console.warn("clipboard search:", e); }
        const items = rows.map(r => root.entry(r));
        for (const x of items) root.hay(x);
        root.deep = { q: deepProc.q, items };
        root.listed();
      }
    }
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
    const m = x.m, r = [];
    if (m?.app) r.push(["source", m.app]);
    if (m?.t) r.push(["copied", Fmt.when(m.t, Date.now())]);
    if (x.pinned) r.push(["pinned", Fmt.when(x.pinned.at, Date.now())]);
    return r.concat(what);
  }

  // Row objects are reused across keystrokes. What changes one entry (its thumbnail or full decode)
  // marks just that entry stale; a link's row is rebuilt when any card lands. A list reload makes new
  // entries, so metadata is always fresh.
  function stale(id: string): void { const x = root.byId[id]; if (x) x.item = null; }
  function cached(x): var {
    const rev = x.url ? LinkPreview.revision : 0;
    if (!x.item || x.cardRev !== rev) { x.item = root.item(x); x.cardRev = rev; }
    return x.item;
  }

  function sh(x, tail: string, extra: var): void {
    Quickshell.execDetached(["sh", "-c", `${root.getCmd} ${tail}`, "sh", x.id].concat(extra ?? []));
  }
  function tilde(path: string): string { const h = Quickshell.env("HOME"); return path.startsWith(h + "/") ? "~" + path.slice(h.length) : path; }
  function stamp(): string { return new Date().toISOString().slice(0, 19).replace(/[-:]/g, "").replace("T", "-"); }

  // Actions per kind. key: the shortcut that runs it from the list (↵ is the row's own run); keep: stays
  // open (the list changes under it).
  function item(x): var {
    const id = "clip:" + x.id;
    const d = root.details[x.id];
    const a = (name, title, key, run, keep) => ({ id: `${id}:${name}`, title, key, run, keep: !!keep });
    const paste = a("paste", "paste", "↵", () => { Paste.run(root.getCmd, [x.id]); root.used(x); });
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
                   image: d?.full || thumb, imageW: x.image.w, imageH: x.image.h,
                   rows: root.rows(x, [["type", `image (${x.image.fmt})`], ["dimensions", `${x.image.w}×${x.image.h}`], ["size", x.image.size]]) },
        run: paste.run,
        actions: [paste, copy].concat(Tools.has("satty") ? [
          a("edit", "edit in satty (copies the result)", "^e", () => root.sh(x, '> "$2" && satty --filename "$2" --copy-command wl-copy --actions-on-enter save-to-clipboard --early-exit; rm -f "$2"', [`${root.thumbDir}/edit-${Date.now()}.png`]))] : []).concat([
          // Over the windows until closed; the pin owns the file.
          a("pinscreen", "pin on screen", "^t", () => {
            const f = `${Pins.dir}/clip-${Date.now()}.png`;
            Pins.fromCommand(["sh", "-c", `mkdir -p "$(dirname "$2")" && ${root.getCmd} > "$2"`, "sh", x.id, f], f);
          }),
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
      const wl = t => () => Paste.copy(t);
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
    const m = x.m;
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
    const x = root.byId[id];
    if (!x || root.details[id] || x.url) return;
    detailProc.running = false;
    detailProc.entry = id;
    detailProc.isImage = !!x.image;
    detailProc.command = x.image
      ? ["python3", "-I", root.clipDb, "full", root.thumbDir, id]
      : ["sh", "-c", `${root.getCmd} | head -c 8192`, "sh", id];
    detailProc.running = true;
  }

  Process {
    id: detailProc
    property string entry
    property bool isImage
    stdout: StdioCollector {
      onStreamFinished: {
        // An image's output names its own entry ("<id> <path>"): a decode cut short by a new selection
        // says nothing, so it can't land on the next entry, and a failed one is simply tried again.
        let id = detailProc.entry, val = { text };
        if (detailProc.isImage) {
          const m = text.trim().match(/^(\S+) (.+)$/);
          if (!m) return;
          id = m[1];
          val = { full: "file://" + m[2] };
        }
        const d = Object.assign({}, root.details);
        d[id] = val;
        root.details = d;
        root.stale(id);
        root.changed();
      }
    }
  }

  function copy(x): void { root.sh(x, "| wl-copy"); }

  // Changes to the store, one at a time; the list reloads after the last.
  property var queue: []
  function write(args: var): void {
    root.queue = root.queue.concat([args]);
    if (!writer.running) root.next();
  }
  function next(): void {
    if (root.queue.length === 0) { root.refresh(); return; }
    writer.command = ["python3", "-I", root.clipDb].concat(root.queue[0]);
    root.queue = root.queue.slice(1);
    writer.running = true;
  }
  Process { id: writer; onExited: root.next() }

  // Pins stay first and never expire.
  function togglePin(x): void { root.write([x.pinned ? "unpin" : "pin", x.id]); }

  // Deleted lately: a list read started before the delete must not bring the entry back.
  property var gone: ({})

  function forget(ids: var): void {
    for (const id of ids) { root.gone[id] = Date.now(); delete root.byId[id]; delete root.details[id]; }
    root.entries = root.entries.filter(e => !root.gone[e.id]);
    root.removed();
    root.changed();
  }
  function remove(x): void {
    root.forget([x.id]);
    Quickshell.execDetached(["sh", "-c", 'rm -f "$1/$2.png" "$1/$2".full.*', "sh", root.thumbDir, x.id]);
    root.write(["delete", x.id]);
  }
  function removeFrom(app: string): void {
    root.forget(root.entries.filter(e => !e.pinned && e.m.app === app).map(e => e.id));
    root.write(["delete-app", app]);
  }

  Process {
    id: list
    command: ["sh", "-c", '[ -f "$1" ] || exit 0; exec sqlite3 -cmd ".timeout 2000" -json "$1" "$2"', "sh", root.dbPath, ClipQuery.recent(root.window)]
    stdout: StdioCollector {
      onStreamFinished: {
        let rows = [];
        try { rows = JSON.parse(text || "[]"); } catch (e) { console.warn("clipboard list:", e); }
        // Fresh entries, so metadata is current; ids are never reused, so details stay valid.
        root.byId = {};
        const now = Date.now();
        const all = rows.filter(r => now - (root.gone[String(r.id)] ?? 0) >= 5000).map(r => root.entry(r));
        root.total = rows[0]?.total ?? 0;
        root.deep = { q: "", items: [] };
        root.asked = "";
        // Prepare search text now, while the list lands at open, not on the first keystroke.
        for (const x of all) root.hay(x);
        root.entries = all;
        // Cards for the newest links only; older ones are fetched when a search shows them.
        all.filter(x => x.url).slice(0, root.prefetch).forEach(x => root.preview(x));
        root.makeThumbs(all.filter(x => x.image).slice(0, 40).map(x => x.id));
        root.listed();
        root.changed();
        if (root.again) { root.again = false; root.refresh(); }
      }
    }
  }

  // Thumbnails for image entries we haven't seen, 480 px wide at most.
  function makeThumbs(ids: var): void {
    const todo = ids.filter(id => !(id in root.thumbs));
    if (todo.length === 0 || thumbProc.running) return;
    thumbProc.ids = todo;
    thumbProc.command = ["python3", "-I", root.clipDb, "thumbs", root.thumbDir].concat(todo);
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

  // Create the store (importing cliphist's history once) and drop thumbnails of entries gone from it.
  Component.onCompleted: root.write(["init", root.thumbDir])
  Connections { target: writer; function onExited() { root.ready = true; } }
}
