pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.Services
import "../Helpers/Fuzzy.js" as Fuzzy

// Desktop applications. Ranked by fuzzy score, then how often they were opened from the launcher
// (usage.json in the state dir), then name.
// Each entry's item and lowercased haystack are built once per index, so a keystroke only scores and
// sorts: the launcher's views keep delegates for items they have seen (ScriptModel, keyed by id).
Scope {
  id: root
  property var usage: ({})
  readonly property int limit: 60
  property int total: 0
  property var index: null  // [{e, hay, item}], rebuilt by reindex()

  function reindex(): void {
    root.index = DesktopEntries.applications.values.filter(e => !e.noDisplay).map(e => ({
      e,
      hay: [e.name, e.genericName, (e.keywords ?? []).join(" "), e.comment, e.id].map(f => Fuzzy.prep(f)),
      item: null,
    }));
    root.total = root.index.length;
    root.gen++;
    Icons.request(root.index.map(x => x.e.icon));
  }

  // New icon paths arrived: rebuild items on next query.
  function dropItems(): void { for (const x of root.index ?? []) x.item = null; }

  // Entries that missed "fir" can't match "fire": rescore only the hits of the longest searched prefix.
  readonly property var narrow: Fuzzy.narrow()
  property int gen: 0
  function query(q: string): var {
    if (!root.loaded) root.load();
    if (!root.index) root.reindex();
    const ql = q.toLowerCase(), qm = Fuzzy.qmask(ql);
    const pool = Fuzzy.pool(root.narrow, ql, root.index, root.gen);
    const scored = [], hits = [];
    for (const x of pool) {
      const s = Fuzzy.bestP(ql, x.hay, qm);
      if (s === null) continue;
      hits.push(x);
      scored.push({ x, s, u: root.usage[x.e.id]?.count ?? 0 });
    }
    Fuzzy.keep(root.narrow, ql, hits);
    scored.sort((a, b) => b.s - a.s || b.u - a.u || a.x.hay[0].t.localeCompare(b.x.hay[0].t));
    return scored.slice(0, root.limit).map(({ x }) => x.item ?? (x.item = root.item(x.e)));
  }

  function item(e): var {
    const id = "app:" + e.id;
    return {
      id,
      section: "apps",
      title: e.name,
      sub: e.genericName || e.comment || "",
      kind: "app",
      icon: Icons.url(e.icon),
      glyph: "",
      image: "",
      // A getter, so usage and running state are current whenever the preview shows.
      get preview() {
        const used = root.usage[e.id];
        const ws = root.runningOn(e);
        return {
          title: e.name,
          sub: e.id,
          rows: [
            ["exec", e.execString],
            ["opened", used ? `${used.count}×` : "never"],
            ["last", used ? root.ago(used.last) : "—"],
            ["running", ws ? `yes · ws ${ws}` : "no"],
          ],
        };
      },
      run: () => root.launch(e),
      // A getter: focus and close are offered only while the app has a window.
      get actions() {
        const w = root.windowOf(e);
        const at = w ? `address:${String(w.address).startsWith("0x") ? w.address : "0x" + w.address}` : "";
        return [{ id: id + ":open", title: "open", key: "↵", run: () => root.launch(e) }]
          .concat(w ? [
            { id: id + ":focus", title: `focus its window (ws ${w.workspace?.id ?? "?"})`, key: "^f", run: () => Hyprland.dispatch(`hl.dsp.focus({ window = "${at}" })`) },
            { id: id + ":close", title: "close its window", key: "^q", run: () => Hyprland.dispatch(`hl.dsp.window.close({ window = "${at}" })`) },
          ] : [])
          .concat((e.actions ?? []).map((a, i) => ({
            id: `${id}:a${i}`,
            title: a.name.toLowerCase(),
            run: () => root.launch(e, a),
          })))
          .concat(root.usage[e.id] ? [{ id: id + ":reset", title: "forget how often it was opened", keep: true, run: () => root.forget(e.id) }] : []);
      },
    };
  }

  // action: one of e.actions, or none for the app itself.
  function launch(e, action): void {
    root.record(e.id);
    const prefix = Settings.launchPrefix ?? [];
    if (prefix.length) Quickshell.execDetached(prefix.concat([e.id + ".desktop" + (action ? ":" + action.id : "")]));
    else (action ?? e).execute();
  }

  function record(id: string): void {
    const u = Object.assign({}, root.usage);
    u[id] = { count: (u[id]?.count ?? 0) + 1, last: Date.now() };
    root.usage = u;
    file.setText(JSON.stringify(u));
  }

  // An open window of this app (HyprlandToplevel), or null.
  function windowOf(e): var {
    const ids = [e.id, e.startupClass].filter(Boolean).map(s => s.toLowerCase());
    return Hyprland.toplevels.values.find(t => ids.includes((t.lastIpcObject?.class ?? t.wayland?.appId ?? "").toLowerCase())) ?? null;
  }
  // Workspace of an open window of this app, or 0.
  function runningOn(e): int { return root.windowOf(e)?.workspace?.id ?? 0; }

  function forget(id: string): void {
    const u = Object.assign({}, root.usage);
    delete u[id];
    root.usage = u;
    file.setText(JSON.stringify(u));
  }

  function ago(ms: real): string {
    const m = Math.round((Date.now() - ms) / 60000);
    if (m < 1) return "just now";
    if (m < 60) return `${m}m ago`;
    if (m < 1440) return `${Math.round(m / 60)}h ago`;
    return `${Math.round(m / 1440)}d ago`;
  }

  // Read synchronously on first query so the first frame is already ranked by usage.
  property bool loaded: false
  function load(): void {
    root.loaded = true;
    try { root.usage = JSON.parse(file.text() || "{}") ?? {}; } catch (e) { root.usage = {}; }
  }

  FileView {
    id: file
    path: Settings.stateDir + "/usage.json"
    blockLoading: true
    printErrors: false  // missing until the first launch
  }
}
