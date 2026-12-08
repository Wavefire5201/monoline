import QtQuick
import Quickshell
import Quickshell.Io
import qs.Services
import "../Helpers/Fuzzy.js" as Fuzzy

// Emoji picker (assets/emoji.json, from noctalia, MIT). Loaded on first query, so it costs nothing until
// used. Recently picked come first on an empty query; Enter copies with wl-copy.
Scope {
  id: root
  property var list: null  // [{e, name, hay}]
  property var usage: ({})  // emoji -> {count, last}
  readonly property var narrow: Fuzzy.narrow()
  property var recent: null  // the list by last use, for the empty query  // rescore only the hits of the longest searched prefix

  function load(): void {
    if (root.list) return;
    let data = [];
    try { data = JSON.parse(data_.text()); } catch (e) { console.warn("emoji.json:", e); }
    root.list = data.map(x => ({ e: x.emoji, name: x.name, cat: x.category, low: Fuzzy.prep(x.name),
                                 hay: Fuzzy.prep([...(x.keywords ?? []), x.category].join(" ")) }));
    try { root.usage = JSON.parse(usageFile.text() || "{}") ?? {}; } catch (e) { root.usage = {}; }
  }

  function query(q: string, limit: int): var {
    root.load();
    let hits;
    if (!q) {
      const used = u => root.usage[u.e]?.last ?? 0;
      // Recently picked first; sorted once per pick, not per keystroke.
      if (!root.recent) root.recent = root.list.slice().sort((a, b) => used(b) - used(a));
      hits = root.recent;
    } else {
      const ql = q.toLowerCase(), qm = Fuzzy.qmask(ql), scored = [], found = [];
      const pool = Fuzzy.pool(root.narrow, ql, root.list, 0);
      for (const x of pool) {
        // The name counts fully; keywords and category a third, as in Fuzzy.best.
        const n = Fuzzy.scoreP(ql, x.low, qm);
        const s = n ?? ((Fuzzy.scoreP(ql, x.hay, qm) ?? NaN) / 3);
        if (isNaN(s)) continue;
        found.push(x);
        scored.push({ x, s: s + (root.usage[x.e]?.count ?? 0) });
      }
      Fuzzy.keep(root.narrow, ql, found);
      scored.sort((a, b) => b.s - a.s);
      hits = scored.map(h => h.x);
    }
    return hits.slice(0, limit).map(x => x.item ?? (x.item = root.item(x)));  // rows never change
  }

  function item(x): var {
    const paste = () => root.pick(x.e, true), copy = () => root.pick(x.e, false);
    const cp = [...x.e].map(c => "U+" + c.codePointAt(0).toString(16).toUpperCase().padStart(4, "0")).join(" ");
    return {
      id: "emoji:" + x.e, section: "emoji", kind: "emoji", icon: "", glyph: x.e, image: "",
      title: x.name, sub: x.cat,
      preview: { title: x.name, sub: x.cat, text: "" },
      run: paste,
      actions: [
        { id: "emoji:" + x.e + ":paste", title: "paste", key: "↵", run: paste },
        { id: "emoji:" + x.e + ":copy", title: "copy", key: "⇧↵", run: copy },
        { id: "emoji:" + x.e + ":cp", title: `copy the codepoint (${cp})`, key: "^u", run: () => Quickshell.execDetached(["wl-copy", "--", cp]) },
      ],
    };
  }

  function pick(e: string, paste: bool): void {
    if (paste) Paste.text(e);
    else Quickshell.execDetached(["wl-copy", "--", e]);
    const u = Object.assign({}, root.usage);
    u[e] = { count: (u[e]?.count ?? 0) + 1, last: Date.now() };
    root.recent = null;
    root.usage = u;
    usageFile.setText(JSON.stringify(u));
  }

  FileView { id: data_; path: Qt.resolvedUrl("../assets/emoji.json"); blockLoading: true }
  FileView { id: usageFile; path: Settings.stateDir + "/emoji-usage.json"; blockLoading: true; printErrors: false }
}
