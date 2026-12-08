pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Theme

// Persisted user settings: $HAIRLINE_CONFIG_DIR/settings.json (default ~/.config/hairline).
Singleton {
  id: root

  readonly property string dir: Quickshell.env("HAIRLINE_CONFIG_DIR") || Quickshell.env("HOME") + "/.config/hairline"
  readonly property string stateDir: Quickshell.env("HAIRLINE_STATE_DIR") || Quickshell.env("HOME") + "/.local/state/hairline"

  property alias font: adapter.font
  property alias launcherLook: adapter.launcherLook
  property alias coffee: adapter.coffee
  property alias aiCollector: adapter.aiCollector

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
    onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter(); }

    JsonAdapter {
      id: adapter
      property string font: "iosevka"
      property string launcherLook: "fzf"
      property bool coffee: false
      property string aiCollector: Quickshell.env("HOME") + "/.config/noctalia/plugins/ai-usage-lite/collector.py"
    }
  }
}
