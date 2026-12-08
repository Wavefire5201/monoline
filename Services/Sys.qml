pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// CPU and memory from /proc, sampled every 2 s.
Singleton {
  id: root

  property real cpu: 0          // 0–100
  property var cpuHistory: []   // last 5 samples, oldest first
  property real mem: 0          // 0–100 (MemTotal - MemAvailable)

  property var _prev: null

  function sampleCpu(text: string): void {
    const f = text.split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
    const idle = f[3] + (f[4] || 0);
    const total = f.reduce((a, b) => a + b, 0);
    if (root._prev) {
      const dt = total - root._prev.total;
      if (dt > 0) {
        root.cpu = Math.max(0, Math.min(100, 100 * (1 - (idle - root._prev.idle) / dt)));
        root.cpuHistory = root.cpuHistory.concat([root.cpu]).slice(-5);
      }
    }
    root._prev = { idle, total };
  }

  function sampleMem(text: string): void {
    const get = k => Number((text.match(new RegExp(`^${k}:\\s+(\\d+)`, "m")) || [0, 0])[1]);
    const total = get("MemTotal");
    if (total > 0) root.mem = 100 * (total - get("MemAvailable")) / total;
  }

  FileView { id: stat; path: "/proc/stat"; onLoaded: root.sampleCpu(text()) }
  FileView { id: meminfo; path: "/proc/meminfo"; onLoaded: root.sampleMem(text()) }

  Timer {
    interval: 2000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: { stat.reload(); meminfo.reload(); }
  }
}
