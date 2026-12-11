pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Images pinned over the screen (Pins/PinLayer.qml draws them). region() grabs a region with slurp
// and grim and pins it where it was, so it sits exactly over what it shows until moved; file() pins
// an image centred on the focused screen. A grabbed file lives in the cache and goes with its pin.
Singleton {
  id: root
  // {pid, file, own, screen, x0, y0, w0, h0}: x0, y0 in the screen's logical pixels (-1: centre it); w0, h0 0 =
  // the image's own size. A ListModel, so adding one leaves the others' frames (moved, zoomed) alone.
  readonly property ListModel model: ListModel {}
  readonly property int count: model.count
  property int next: 1
  readonly property string dir: Settings.cacheDir + "/pins"

  function add(p: var): void { root.model.append(Object.assign({ pid: root.next++ }, p)); }
  function close(pid: int): void {
    for (let i = 0; i < root.model.count; i++) {
      const p = root.model.get(i);
      if (p.pid !== pid) continue;
      if (p.own) Quickshell.execDetached(["rm", "-f", p.file]);
      root.model.remove(i);
      return;
    }
  }
  function clear(): void { while (root.model.count) root.close(root.model.get(0).pid); }

  function region(): void {
    if (grab.running) return;
    const f = `${root.dir}/${Date.now()}.png`;
    // The launcher may still be fading out: let it go first so it isn't in the picture.
    grab.command = ["sh", "-c", 'mkdir -p "$(dirname "$1")"; sleep 0.25; g=$(slurp -d) || exit 1; grim -g "$g" "$1" && echo "$g"', "sh", f];
    grab.file = f;
    grab.running = true;
  }
  function file(path: string): void {
    const s = Wm.focusedScreen;
    root.add({ file: path, own: false, screen: s?.name ?? "", x0: -1, y0: -1, w0: 0, h0: 0 });
  }
  // Runs cmd (writing `path`), then pins path; the pin owns it.
  function fromCommand(cmd: var, path: string): void {
    const p = writer.createObject(root, { command: cmd, path });
    p.running = true;
  }

  Process {
    id: grab
    property string file
    stdout: StdioCollector {
      onStreamFinished: {
        // "x,y wxh" in global logical pixels.
        const m = text.trim().match(/^(-?\d+),(-?\d+) (\d+)x(\d+)$/);
        if (!m) return;
        const [x, y, w, h] = m.slice(1).map(Number);
        const s = Quickshell.screens.find(s => x >= s.x && x < s.x + s.width && y >= s.y && y < s.y + s.height) ?? Wm.focusedScreen;
        root.add({ file: grab.file, own: true, screen: s?.name ?? "", x0: x - (s?.x ?? 0), y0: y - (s?.y ?? 0), w0: w, h0: h });
      }
    }
  }
  Component {
    id: writer
    Process {
      id: proc
      property string path
      onExited: code => {
        if (code === 0) root.add({ file: proc.path, own: true, screen: Wm.focusedScreen?.name ?? "", x0: -1, y0: -1, w0: 0, h0: 0 });
        proc.destroy();
      }
    }
  }
}
