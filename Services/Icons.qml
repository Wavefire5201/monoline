pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Icon name → file:// URL via scripts/icon-resolve.py, cached in ~/.cache/hairline/icons.json.
// Not image://icon: its QIcon engines keep every parsed SVG alive (~45 MB after a few launcher searches).
// The script also pre-renders SVGs to 64 px PNGs (--raster): rasterising SVGs in-process still left
// ~30 MB of heap behind, small PNGs cost next to nothing.
// The first request of a session re-resolves its whole batch (--fresh), which picks up a theme change;
// after that only unseen names go to the script. `revision` bumps when new paths arrive.
Singleton {
  id: root
  property var map: ({})
  property int revision: 0
  property bool checked: false
  property var pending: []
  readonly property string cache: Settings.cacheDir + "/icons.json"
  readonly property string script: Qt.resolvedUrl("../scripts/icon-resolve.py").toString().replace("file://", "")

  function url(name: string): string {
    if (!name) return "";
    if (!root.loaded) root.load();
    const p = root.map[name];
    return p ? "file://" + p : "";
  }

  function request(names: var): void {
    if (!root.loaded) root.load();
    const want = names.filter(n => n && (!root.checked || !(n in root.map)));
    if (want.length === 0) return;
    root.pending = [...new Set(root.pending.concat(want))];
    if (!proc.running) root.run();
  }

  function run(): void {
    const batch = root.pending;
    root.pending = [];
    proc.batch = batch;
    proc.command = ["python3", root.script, "--cache", root.cache, "--raster", Settings.cacheDir + "/icons"].concat(root.checked ? [] : ["--fresh"], batch);
    root.checked = true;
    proc.running = true;
  }

  property bool loaded: false
  function load(): void {
    root.loaded = true;
    try { root.map = JSON.parse(file.text() || "{}").icons ?? {}; } catch (e) { root.map = {}; }
  }

  FileView {
    id: file
    path: root.cache
    blockLoading: true
    printErrors: false
  }

  Process {
    id: proc
    property var batch: []
    stdout: StdioCollector {
      onStreamFinished: {
        let icons = {};
        try { icons = JSON.parse(text).icons ?? {}; } catch (e) { console.warn("icon-resolve:", e); }
        // Remember misses as "" so they aren't asked for again this session.
        for (const n of proc.batch) if (!(n in icons)) icons[n] = "";
        root.map = Object.assign({}, root.map, icons);
        root.revision++;
      }
    }
    stderr: StdioCollector { onStreamFinished: if (text.trim()) console.warn("icon-resolve:", text.trim()) }
    onExited: if (root.pending.length) root.run()
  }
}
