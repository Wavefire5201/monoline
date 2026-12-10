pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Which optional programs are installed, and the user's Pictures and Downloads folders (xdg-user-dir),
// read once at startup. Actions that need a missing program are left out of the launcher.
Singleton {
  id: root

  readonly property var optional: ["satty", "imv", "tesseract", "grim", "slurp", "brightnessctl", "hyprlock", "loginctl", "systemctl"]
  property var found: []
  property string pictures: Quickshell.env("HOME") + "/Pictures"
  property string downloads: Quickshell.env("HOME") + "/Downloads"
  property bool ready: false

  function has(name: string): bool { return root.found.includes(name); }

  Process {
    running: true
    command: ["sh", "-c", 'for t; do command -v "$t" >/dev/null 2>&1 && echo "$t"; done; echo @@\n'
      + 'command -v xdg-user-dir >/dev/null 2>&1 && { xdg-user-dir PICTURES; xdg-user-dir DOWNLOAD; }', "sh"].concat(root.optional)
    stdout: StdioCollector {
      onStreamFinished: {
        const [tools, dirs] = text.split("@@\n");
        root.found = tools.split("\n").filter(Boolean);
        const [pic, dl] = (dirs ?? "").split("\n");
        const home = Quickshell.env("HOME");
        // xdg-user-dir answers $HOME for a folder that isn't set; keep the default then.
        if (pic && pic !== home) root.pictures = pic;
        if (dl && dl !== home) root.downloads = dl;
        root.ready = true;
      }
    }
  }
}
