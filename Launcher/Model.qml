import QtQuick
import Quickshell
import qs.Providers
import qs.Services

// Launcher state shared by both looks: query, mode, results, selection and the ^l actions list.
// Item shape: {id, section, title, sub, kind, icon, glyph, image, preview, run(), actions: [{title, run()}]}
Scope {
  id: model
  property string query: ""
  property string mode: ""
  property int selected: 0
  property bool actionsOpen: false
  property int actionSelected: 0

  // Tab order. "" searches every provider.
  readonly property var modes: [
    { id: "", name: "run" },
    { id: "apps", name: "apps" },
    { id: "clip", name: "clipboard" },
    { id: "emoji", name: "emoji" },
  ]
  readonly property string modeName: modes.find(m => m.id === mode)?.name ?? mode
  readonly property string placeholder: ({ "": "search apps, clipboard, :emoji, math · ? for help", apps: "search apps", clip: "search clipboard", emoji: "search emoji", help: "search keys, glyphs, the bar" })[mode] ?? ""
  readonly property var sectionNames: Object.assign({ apps: "applications", clip: "clipboard", calc: "calculator", commands: "commands", emoji: "emoji" }, help.sections)

  // Not a binding: DesktopEntries fills in one entry at a time on first use, and a binding re-ran the
  // whole query per entry (259× on open, ~130 MB of garbage). Refresh explicitly, debounce the rest.
  property var items: []

  // Recent refreshes and keystroke-to-frame latencies (200–400 of them), for the debug target's perf().
  property var perfLog: []
  // keep: a background refresh (link cards, thumbnails, icons landing) leaves a selection you moved (or
  // opened ^l on) on the same item; an untouched one stays on the top row, so an entry arriving there
  // is selected. A new query or mode starts at the top.
  function refresh(keep: bool): void {
    const t0 = Date.now();
    const q = model.query.trim();
    const keepId = keep && (model.selected > 0 || model.actionsOpen) ? model.current?.id : undefined;
    let next;
    switch (model.mode) {
    case "":
      // ":name" picks an emoji; otherwise answers and commands sit above apps, clipboard hits below.
      next = q.startsWith(":") ? emoji.query(q.slice(1), 60)
           : cmds.menuOf(q) ? cmds.query(q, 200)  // "settings", "font …": the menu alone
           : calc.query(q).concat(cmds.query(q, 5), apps.query(q), q ? clip.query(q, 3, false) : []);
      break;
    case "apps": next = apps.query(q); break;
    case "clip": next = clip.query(q, 100, true); break;
    case "emoji": next = emoji.query(q, 300); break;
    case "help": next = help.query(q); break;
    default: next = [];
    }
    const i = keepId ? next.findIndex(x => x.id === keepId) : -1;
    model.items = next;
    model.selected = Math.max(0, i);
    // The ^l list stays open only while its item survives a background refresh.
    if (i < 0) model.actionsOpen = false;
    model.wantDetail();
    if (!keep) { perfLog.push({ k: "search", mode: model.mode, n: q.length, ms: Date.now() - t0 }); if (perfLog.length > 400) perfLog.splice(0, 200); }
  }
  readonly property int total: mode === "clip" ? clip.total : mode === "emoji" ? (emoji.list?.length ?? 0)
                             : mode === "help" ? help.items.length : apps.total
  readonly property var current: items[selected] ?? null
  readonly property var actions: current?.actions ?? []

  // "?" alone in run mode opens the help; ^/ toggles it from any mode and back.
  property string beforeHelp: ""
  function toggleHelp(): void {
    if (mode === "help") mode = beforeHelp;
    else { beforeHelp = mode; mode = "help"; }
  }
  onQueryChanged: { cmds.armed = ""; if (mode === "" && query === "?") { beforeHelp = ""; mode = "help"; } else refresh(); }
  onModeChanged: { query = ""; refresh(); }

  Timer { id: settle; interval: 60; onTriggered: { apps.reindex(); model.refresh(true); } }
  Connections {
    target: DesktopEntries.applications
    function onValuesChanged() { settle.restart(); }
  }
  Connections {
    target: Icons
    function onRevisionChanged() { apps.dropItems(); model.refresh(true); }
  }

  // The selected clipboard entry is decoded in full for the preview (no-op once done).
  function wantDetail(): void { if (current?.clipId) clip.detail(current.clipId); }
  onSelectedChanged: wantDetail()

  function move(d: int): void {
    if (actionsOpen) actionSelected = Math.max(0, Math.min(actions.length - 1, actionSelected + d));
    else selected = Math.max(0, Math.min(items.length - 1, selected + d));
  }

  function cycleMode(d: int): void {
    const i = modes.findIndex(m => m.id === mode);
    mode = modes[(i + d + modes.length) % modes.length].id;
  }

  function toggleActions(): void {
    if (!current || actions.length === 0) return;
    actionSelected = 0;
    actionsOpen = !actionsOpen;
  }

  // Runs the selection (or the selected action); returns true if the launcher should close.
  function activate(): bool {
    const target = actionsOpen ? actions[actionSelected] : current;
    if (!target) return false;
    target.run();
    if (target.keep) kept();
    return !target.keep;
  }
  // After a command that leaves the launcher open: show its new state, on the same row.
  function kept(): void { actionsOpen = false; refresh(true); }

  Apps { id: apps }
  Help { id: help }
  Emoji { id: emoji }
  Commands { id: cmds; onOpenMenu: prefix => model.query = prefix }
  // An answer is part of the query's result, so it lands on top and selected (no keep).
  Calc { id: calc; onAnswered: model.refresh() }
  // A deleted row leaves at once, and the selection stays where it was (on the entry after it).
  Clipboard {
    id: clip
    onChanged: cards.restart()
    onListed: model.refresh(true)
    onRemoved: { const at = model.selected; model.refresh(true); model.selected = Math.max(0, Math.min(at, model.items.length - 1)); }
  }
  // Cards, favicons and thumbnails land one by one; batch their refreshes.
  Timer { id: cards; interval: 200; onTriggered: model.refresh(true) }
  Connections {
    target: LinkPreview
    function onRevisionChanged() { if (model.mode === "clip" || model.query) cards.restart(); }
  }
  // The launcher window outlives a close (reopening is then instant); each open starts fresh.
  function begin(m: string): void {
    actionsOpen = false;
    query = "";
    mode = m;
    selected = 0;
    clip.refresh();
    refresh();
  }
  function end(): void { calc.stop(); actionsOpen = false; }
}
