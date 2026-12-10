pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// AI plan usage from an optional collector (a uv PEP-723 script named by the aiCollector setting). providers: [{id, ok, pct, className, tooltip}].
Singleton {
  id: root

  property var providers: []
  // Why the last run failed; logged, so `qs log` shows it.
  property string error: ""
  onErrorChanged: if (error) console.warn("ai collector:", error)
  readonly property bool active: providers.some(p => p.ok)

  readonly property var labels: ({ claude: "cl", codex: "cx", codex2: "cx²", antigravity: "ag", opencode: "go" })

  readonly property bool enabled: Settings.loaded && Settings.aiCollector !== ""
  onEnabledChanged: if (!enabled) providers = []

  function refresh(): void { if (enabled && !proc.running) proc.running = true; }

  Process {
    id: proc
    command: ["uv", "run", "--script", Settings.aiCollector,
      "--order", Settings.aiOrder, "--codex2-profile", Settings.aiCodex2Profile]
      .concat(Settings.aiOrder.split(",").map(id => `--${id}-enabled`))
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          root.providers = JSON.parse(text.trim()).providers ?? [];
          root.error = "";
        } catch (e) {
          root.error = String(e);
        }
      }
    }
    stderr: StdioCollector { onStreamFinished: if (text.trim()) root.error = text.trim().split("\n").pop() }
  }

  // A collector stuck on a locked keyring would block every later refresh.
  Timer {
    interval: 60000
    running: proc.running
    onTriggered: { proc.signal(15); root.error = "collector timed out after 60 s"; }
  }

  Timer { interval: Settings.aiInterval * 1000; repeat: true; running: root.enabled; triggeredOnStart: true; onTriggered: root.refresh() }
}
