pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Theme

// Persisted user settings: $MONOLINE_CONFIG_DIR/settings.json (default $XDG_CONFIG_HOME/monoline).
Singleton {
  id: root

  readonly property string dir: Quickshell.env("MONOLINE_CONFIG_DIR") || (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/monoline"
  readonly property string cacheDir: Quickshell.env("MONOLINE_CACHE_DIR") || (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/monoline"
  readonly property string stateDir: Quickshell.env("MONOLINE_STATE_DIR") || (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/monoline"

  // True once settings.json has been read (or found missing), so nothing acts on the defaults first.
  property bool loaded: false
  property alias font: adapter.font
  property alias launcherLook: adapter.launcherLook
  property alias coffee: adapter.coffee
  property alias barOpacity: adapter.barOpacity
  property alias currencies: adapter.currencies
  property alias aiCollector: adapter.aiCollector
  property alias aiOrder: adapter.aiOrder
  property alias aiCodex2Profile: adapter.aiCodex2Profile
  property alias aiInterval: adapter.aiInterval
  property alias fontSize: adapter.fontSize
  property alias clock24: adapter.clock24
  property alias barLeft: adapter.barLeft
  property alias barCenter: adapter.barCenter
  property alias barRight: adapter.barRight
  property alias segmentOptions: adapter.segmentOptions
  property alias launchPrefix: adapter.launchPrefix
  property alias clipboardKeepDays: adapter.clipboardKeepDays
  property alias lockScreen: adapter.lockScreen
  property alias idleLockMinutes: adapter.idleLockMinutes
  property alias idleOffMinutes: adapter.idleOffMinutes
  property alias polkitAgent: adapter.polkitAgent

  // Bar segments by name, in their default places. Any name may go in any of the three lists.
  readonly property var segmentNames: ["workspaces", "media", "title", "tray", "privacy", "ai", "sys", "network", "battery", "bt", "brightness", "volume", "coffee", "notif", "clock"]
  function setFontSize(px: int): bool {
    if (!(px >= 10 && px <= 24)) { console.warn(`font size ${px} out of range; use 10–24`); return false; }
    root.fontSize = px;
    return true;
  }
  // Show or hide a segment: hiding takes it out of its list; showing puts it back at the end of `side`.
  function setSegment(name: string, shown: bool, side: string): bool {
    if (!root.segmentNames.includes(name)) { console.warn(`unknown bar segment "${name}"`); return false; }
    const lists = { left: [...root.barLeft], center: [...root.barCenter], right: [...root.barRight] };
    for (const k in lists) lists[k] = lists[k].filter(n => n !== name);
    if (shown) lists[side in lists ? side : "right"].push(name);
    root.barLeft = lists.left; root.barCenter = lists.center; root.barRight = lists.right;
    return true;
  }
  // Per-segment options and their defaults; only options that differ from the default are stored.
  readonly property var segmentDefaults: ({
    sys: { cpu: true, cpuGraph: true, mem: true, memGraph: false, gpu: false, temp: false, swap: false, net: false },
  })
  function segmentOption(seg: string, key: string): bool {
    return root.segmentOptions?.[seg]?.[key] ?? root.segmentDefaults[seg]?.[key] ?? false;
  }
  function setSegmentOption(seg: string, key: string, on: bool): bool {
    if (!(key in (root.segmentDefaults[seg] ?? {}))) { console.warn(`bar segment "${seg}" has no option "${key}"`); return false; }
    const all = Object.assign({}, root.segmentOptions ?? {}), mine = Object.assign({}, all[seg] ?? {});
    if (on === root.segmentDefaults[seg][key]) delete mine[key]; else mine[key] = on;
    if (Object.keys(mine).length) all[seg] = mine; else delete all[seg];
    root.segmentOptions = all;
    return true;
  }

  // Put a segment at `index` of `side`'s list (dragging it on the bar), taking it out of wherever it was.
  function placeSegment(name: string, side: string, index: int): bool {
    if (!root.segmentNames.includes(name) || !["left", "center", "right"].includes(side)) {
      console.warn(`can't place bar segment "${name}" on "${side}"`);
      return false;
    }
    const lists = { left: [...root.barLeft], center: [...root.barCenter], right: [...root.barRight] };
    for (const k in lists) lists[k] = lists[k].filter(n => n !== name);
    lists[side].splice(Math.max(0, Math.min(index, lists[side].length)), 0, name);
    root.barLeft = lists.left; root.barCenter = lists.center; root.barRight = lists.right;
    return true;
  }
  // Where a segment goes when it's shown again: its place in the default layout.
  function defaultSide(name: string): string {
    return ["workspaces", "media"].includes(name) ? "left" : name === "title" ? "center" : "right";
  }
  // Which list a segment is in ("left", "center", "right"), or "" when hidden.
  function segmentSide(name: string): string {
    return root.barLeft.includes(name) ? "left" : root.barCenter.includes(name) ? "center" : root.barRight.includes(name) ? "right" : "";
  }
  // Move a shown segment one place earlier (-1) or later (+1) within its list.
  function moveSegment(name: string, d: int): void {
    const side = root.segmentSide(name);
    if (!side) return;
    const key = { left: "barLeft", center: "barCenter", right: "barRight" }[side];
    const l = [...root[key]], i = l.indexOf(name), j = i + d;
    if (j < 0 || j >= l.length) return;
    [l[i], l[j]] = [l[j], l[i]];
    root[key] = l;
  }

  // Any installed family, the bundled "Iosevka", or an old font id.
  function setFont(family: string): bool {
    if (!Fonts.known(family)) {
      console.warn(`unknown font "${family}": not an installed family (see listFonts)`);
      return false;
    }
    root.font = family;
    return true;
  }

  function setLauncherLook(look: string): bool {
    if (look !== "fzf" && look !== "palette") {
      console.warn(`unknown launcher look "${look}"; use fzf or palette`);
      return false;
    }
    root.launcherLook = look;
    return true;
  }

  function setBarOpacity(v: real): bool {
    if (!(v >= 0.3 && v <= 1)) {
      console.warn(`bar opacity ${v} out of range; use 0.3–1`);
      return false;
    }
    root.barOpacity = v;
    return true;
  }

  // The directory must exist before FileView can write, so the path is set once mkdir finishes.
  Process {
    running: true
    command: ["mkdir", "-p", root.dir, root.stateDir]
    onExited: file.path = root.dir + "/settings.json"
  }

  FileView {
    id: file
    watchChanges: true
    onFileChanged: reload()
    onAdapterUpdated: if (path) writeAdapter()
    onLoaded: root.loaded = true
    onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter(); root.loaded = true; }

    JsonAdapter {
      id: adapter
      property string font: "Iosevka"
      property string launcherLook: "fzf"
      property bool coffee: false
      property real barOpacity: 0.85
      // What "100 usd" converts to in the launcher (ISO codes, in this order).
      property var currencies: ["USD", "EUR", "JPY", "GBP", "CNY"]
      // AI usage segment: off until aiCollector names a collector script (run with `uv run --script`).
      property string aiCollector: ""
      property string aiOrder: "claude,codex,codex2,antigravity,opencode"
      property string aiCodex2Profile: ""
      property int aiInterval: 120
      property int fontSize: 15
      property bool clock24: true
      property var barLeft: ["workspaces", "media"]
      property var barCenter: ["title"]
      property var barRight: ["tray", "privacy", "ai", "sys", "network", "battery", "bt", "brightness", "volume", "coffee", "notif", "clock"]
      property var segmentOptions: ({})
      // Runs apps as PREFIX entry.desktop[:action], e.g. ["app2unit", "--"] or ["uwsm", "app", "--"];
      // empty runs the entry's Exec directly.
      property var launchPrefix: []
      // Clipboard history older than this many days goes (scripts/clip-db reads it); 0 keeps it all. Pins stay.
      property real clipboardKeepDays: 0
      // Opt-in session pieces, for setups without hyprlock/hypridle/a polkit agent. lockScreen makes
      // monoline the locker (power menu, `monoline ipc lock lock`); the idle times are in minutes, 0 off.
      property bool lockScreen: false
      property real idleLockMinutes: 0
      property real idleOffMinutes: 0
      property bool polkitAgent: false
    }
  }
}
