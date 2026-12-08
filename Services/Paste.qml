pragma Singleton
import QtQuick
import Quickshell

// Copy, then paste into the window the launcher was opened over. Runs detached after the launcher
// closes: waits for keyboard focus to return to that window, then sends Ctrl+V (Ctrl+Shift+V in
// terminals). With no window focused it only copies.
Singleton {
  id: root

  readonly property string send: `
    sleep 0.15
    c=$(hyprctl activewindow -j 2>/dev/null | jq -r '.class // empty' | tr '[:upper:]' '[:lower:]')
    [ -n "$c" ] || exit 0
    case "$c" in
      *kitty*|*alacritty*|foot*|*wezterm*|*ghostty*|*konsole*|xterm*|*terminal*|*console*|*rio*) m="CTRL SHIFT" ;;
      *) m=CTRL ;;
    esac
    hyprctl dispatch "hl.dsp.send_shortcut({ mods = \\"$m\\", key = \\"V\\" })" >/dev/null`

  // source: a shell command writing the content to stdout, with its arguments as $1...
  function run(source: string, args: var): void {
    Quickshell.execDetached(["sh", "-c", `${source} | wl-copy || exit 1\n${root.send}`, "sh"].concat(args));
  }
  function text(t: string): void { root.run('printf %s "$1"', [t]); }
  function clip(id: string): void { root.run('cliphist decode "$1"', [id]); }
  function file(path: string): void { root.run('cat "$1"', [path]); }
}
