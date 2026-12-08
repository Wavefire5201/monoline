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

  function load(): void {
    if (root.list) return;
    let data = [];
    try { data = JSON.parse(data_.text()); } catch (e) { console.warn("emoji.json:", e); }
    root.list = data.map(x => ({ e: x.emoji, name: x.name, cat: x.category, low: x.name.toLowerCase(),
                                 hay: [...(x.keywords ?? []), x.category].join(" ").toLowerCase() }));
    try { root.usage = JSON.parse(usageFile.text() || "{}") ?? {}; } catch (e) { root.usage = {}; }
  }

  function query(q: string, limit: int): var {
    root.load();
    let hits;
    if (!q) {
      const used = u => root.usage[u.e]?.last ?? 0;
      hits = root.list.slice().sort((a, b) => used(b) - used(a));
    } else {
      const ql = q.toLowerCase(), scored = [];
      for (const x of root.list) {
        // The name counts fully; keywords and category a third, as in Fuzzy.best.
        const n = Fuzzy.score(ql, x.low, true);
        const s = n ?? ((Fuzzy.score(ql, x.hay, true) ?? NaN) / 3);
        if (isNaN(s)) continue;
        scored.push({ x, s: s + (root.usage[x.e]?.count ?? 0) });
      }
      scored.sort((a, b) => b.s - a.s);
      hits = scored.map(h => h.x);
    }
    return hits.slice(0, limit).map(x => root.item(x));
  }

  function item(x): var {
    const copy = () => root.pick(x.e);
    return {
      id: "emoji:" + x.e, section: "emoji", kind: "emoji", icon: "", glyph: x.e, image: "",
      title: x.name, sub: x.cat,
      preview: { title: x.name, sub: x.cat, text: "" },
      run: copy, actions: [{ id: "emoji:" + x.e + ":copy", title: "copy", run: copy }],
    };
  }

  function pick(e: string): void {
    Quickshell.execDetached(["wl-copy", "--", e]);
    const u = Object.assign({}, root.usage);
    u[e] = { count: (u[e]?.count ?? 0) + 1, last: Date.now() };
    root.usage = u;
    usageFile.setText(JSON.stringify(u));
  }

  FileView { id: data_; path: Qt.resolvedUrl("../assets/emoji.json"); blockLoading: true }
  FileView { id: usageFile; path: Settings.stateDir + "/emoji-usage.json"; blockLoading: true; printErrors: false }
}
