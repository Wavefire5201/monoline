pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Theme

// Persisted user settings: $HAIRLINE_CONFIG_DIR/settings.json (default ~/.config/hairline).
Singleton {
  id: root

  readonly property string dir: Quickshell.env("HAIRLINE_CONFIG_DIR") || Quickshell.env("HOME") + "/.config/hairline"
  readonly property string cacheDir: Quickshell.env("HAIRLINE_CACHE_DIR") || (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/hairline"
  readonly property string stateDir: Quickshell.env("HAIRLINE_STATE_DIR") || Quickshell.env("HOME") + "/.local/state/hairline"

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

  function setFont(id: string): bool {
    if (!Fonts.find(id)) {
      console.warn(`unknown font "${id}"; known: ${Fonts.list.map(f => f.id).join(", ")}`);
      return false;
    }
    adapter.font = id;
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
      property string font: "iosevka"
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
    }
  }
}
