pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Screen backlight through brightnessctl. `available` once a backlight answers; step() changes it and
// fires stepped() once the new level is read, for the OSD.
Singleton {
  id: root
  property bool available: false
  property real level: 0  // 0–1
  signal stepped()

  function parse(text: string): bool {
    const m = text.trim().split("\n").pop()?.split(",") ?? [];
    if (m.length < 4 || !m[3].endsWith("%")) return false;
    root.level = parseInt(m[3]) / 100;
    return true;
  }
  // Percent up (+) or down (-).
  function step(pct: int): void {
    if (!root.available || pct === 0 || setProc.running) return;
    setProc.command = ["brightnessctl", "-m", "-c", "backlight", "set", `${Math.abs(pct)}%${pct > 0 ? "+" : "-"}`];
    setProc.running = true;
  }

  Process {
    running: true
    command: ["brightnessctl", "-m", "-c", "backlight", "info"]
    stdout: StdioCollector { onStreamFinished: root.available = root.parse(text) }
  }
  Process {
    id: setProc
    stdout: StdioCollector { onStreamFinished: if (root.parse(text)) root.stepped() }
  }
}
