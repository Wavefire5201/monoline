pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The screenshots folder (Pictures/Screenshots), newest first: [{name, path, time (s), size, w, h}].
// Read on demand (the menu's screenshots level asks), at most every 2 s unless forced.
Singleton {
  id: root
  property var list: []
  readonly property string dir: Tools.pictures + "/Screenshots"
  property real readAt: 0
  property bool wanted: false
  Connections {
    target: Tools
    function onReadyChanged() { if (root.wanted) root.refresh(true); }
  }
  onDirChanged: { root.list = []; if (root.readAt) root.refresh(true); }

  function refresh(force: bool): void {
    // Not before the Pictures folder is known: until then it is the default, maybe the wrong one.
    if (!Tools.ready) { root.wanted = true; return; }
    if (lister.running || (!force && Date.now() - root.readAt < 2000)) return;
    root.readAt = Date.now();
    lister.running = true;
  }
  // To the trash where gio can, else gone.
  function remove(path: string): void {
    Quickshell.execDetached(["sh", "-c", 'gio trash -- "$1" 2>/dev/null || rm -f -- "$1"', "sh", path]);
    root.list = root.list.filter(s => s.path !== path);
  }

  Process {
    id: lister
    // name<TAB>mtime<TAB>bytes, newest 500, then `file` for the sizes ("PNG image data, 2560 x 1440").
    command: ["bash", "-c", `cd -- "$1" 2>/dev/null || exit 0
      mapfile -t rows < <(find . -maxdepth 1 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \\) -printf '%T@\\t%s\\t%f\\n' | sort -rn | head -500)
      ((\${#rows[@]})) || exit 0
      names=(); for r in "\${rows[@]}"; do names+=("\${r##*$'\\t'}"); done
      paste <(printf '%s\\n' "\${rows[@]}") <(file -b -- "\${names[@]}" | sed -E 's/.*[^0-9]([0-9]+) ?x ?([0-9]+).*/\\1x\\2/; t; s/.*//')`, "bash", root.dir]
    stdout: StdioCollector {
      onStreamFinished: {
        root.list = text.split("\n").filter(Boolean).map(l => {
          const [t, size, name, dims] = l.split("\t");
          const d = (dims ?? "").match(/(\d+) ?x ?(\d+)/);
          return { name, path: root.dir + "/" + name, time: +t, size: +size, w: d ? +d[1] : 0, h: d ? +d[2] : 0 };
        });
      }
    }
  }
}
