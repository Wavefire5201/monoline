pragma Singleton
import QtQuick
import Quickshell

// Copy, then paste into the window the launcher was opened over (scripts/paste-to): only once that
// window has focus again, never into one that took its place. Without one it only copies.
Singleton {
  id: root

  // Hyprland address of the window under the launcher, set when it opens.
  property string target: ""
  readonly property string pasteTo: Qt.resolvedUrl("../scripts/paste-to").toString().replace("file://", "")

  // source: a shell command writing the content to stdout, with its arguments as $1...
  function run(source: string, args: var): void {
    Quickshell.execDetached(["sh", "-c", `pasteTo=$1 target=$2; shift 2\n${source} | wl-copy || exit 1\nexec "$pasteTo" "$target"`, "sh", root.pasteTo, root.target].concat(args));
  }
  function text(t: string): void { root.run('printf %s "$1"', [t]); }
  function clip(id: string): void { root.run('cliphist decode "$1"', [id]); }
  function file(path: string): void { root.run('cat "$1"', [path]); }
  // Copy only: ⇧↵ and the copy actions.
  function copy(t: string): void { Quickshell.execDetached(["wl-copy", "--", t]); }
}
