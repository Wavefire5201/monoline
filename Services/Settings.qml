pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Theme

// Persisted user settings: $MONOLINE_CONFIG_DIR/settings.json (default ~/.config/monoline).
Singleton {
  id: root

  readonly property string dir: Quickshell.env("MONOLINE_CONFIG_DIR") || Quickshell.env("HOME") + "/.config/monoline"
  readonly property string cacheDir: Quickshell.env("MONOLINE_CACHE_DIR") || (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/monoline"
  readonly property string stateDir: Quickshell.env("MONOLINE_STATE_DIR") || Quickshell.env("HOME") + "/.local/state/monoline"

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

  // Bar segments by name, in their default places. Any name may go in any of the three lists.
  readonly property var segmentNames: ["workspaces", "media", "title", "tray", "privacy", "ai", "sys", "network", "battery", "bt", "volume", "coffee", "notif", "clock"]
  function setFontSize(px: int): bool {
    if (!(px >= 10 && px <= 24)) { console.warn(`font size ${px} out of range; use 10–24`); return false; }
    adapter.fontSize = px;
    return true;
  }
  // Show or hide a segment: hiding takes it out of its list; showing puts it back at the end of `side`.
  function setSegment(name: string, shown: bool, side: string): bool {
    if (!root.segmentNames.includes(name)) { console.warn(`unknown bar segment "${name}"`); return false; }
    const lists = { left: [...adapter.barLeft], center: [...adapter.barCenter], right: [...adapter.barRight] };
    for (const k in lists) lists[k] = lists[k].filter(n => n !== name);
    if (shown) lists[side in lists ? side : "right"].push(name);
    adapter.barLeft = lists.left; adapter.barCenter = lists.center; adapter.barRight = lists.right;
    return true;
  }
  // Where a segment goes when it's shown again: its place in the default layout.
  function defaultSide(name: string): string {
    return ["workspaces", "media"].includes(name) ? "left" : name === "title" ? "center" : "right";
  }
  // Which list a segment is in ("left", "center", "right"), or "" when hidden.
  function segmentSide(name: string): string {
    return adapter.barLeft.includes(name) ? "left" : adapter.barCenter.includes(name) ? "center" : adapter.barRight.includes(name) ? "right" : "";
  }
  // Move a shown segment one place earlier (-1) or later (+1) within its list.
  function moveSegment(name: string, d: int): void {
    const side = root.segmentSide(name);
    if (!side) return;
    const key = { left: "barLeft", center: "barCenter", right: "barRight" }[side];
    const l = [...adapter[key]], i = l.indexOf(name), j = i + d;
    if (j < 0 || j >= l.length) return;
    [l[i], l[j]] = [l[j], l[i]];
    adapter[key] = l;
  }

  // Any installed family, the bundled "Iosevka", or an old font id.
  function setFont(family: string): bool {
    if (!Fonts.known(family)) {
      console.warn(`unknown font "${family}": not an installed family (see listFonts)`);
      return false;
    }
    adapter.font = family;
    return true;
  }

  function setLauncherLook(look: string): bool {
    if (look !== "fzf" && look !== "palette") {
      console.warn(`unknown launcher look "${look}"; use fzf or palette`);
      return false;
    }
    adapter.launcherLook = look;
    return true;
  }

  function setBarOpacity(v: real): bool {
    if (!(v >= 0.3 && v <= 1)) {
      console.warn(`bar opacity ${v} out of range; use 0.3–1`);
      return false;
    }
    adapter.barOpacity = v;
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
      property var barRight: ["tray", "privacy", "ai", "sys", "network", "battery", "bt", "volume", "coffee", "notif", "clock"]
    }
  }
}
