pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../Helpers/SysInfo.js" as SysInfo

// CPU and memory from /proc, sampled every 2 s. While the overview is open (detail > 0), also load,
// memory and swap, temperatures, GPU, disks and network, from one shell read per sample.
Singleton {
  id: root

  property real cpu: 0          // 0–100
  property var cpuHistory: []   // last 5 samples, oldest first
  property real mem: 0          // 0–100 (MemTotal - MemAvailable)
  property var memHistory: []   // last 5 samples, oldest first
  property real swap: -1        // 0–100, or -1 with no swap

  // Bar extras (gpu, temperature, network): sampled while extras > 0, without the overview's disk scan.
  property int extras: 0
  property var cpuTemp: null
  property var gpu: null        // {busy, vramUsed, vramTotal, temp}
  property var rx: null         // bytes/s on the default interface
  property var tx: null
  property var _barNet: null

  property var _prev: null
  property var cpuLong: []      // last 30 samples (1 min), for the overview

  property int detail: 0        // open overviews; sampling details only while > 0
  property var info: null       // {load, mem, uptime, cpuTemp, gpu, disks, iface, ip, rx, tx}
  property var _net: null
  onDetailChanged: if (detail > 0 && !probe.running) probe.running = true

  function sensorsOf(text: string): var {
    const sensors = {};
    for (const l of text.split("\n")) {
      const f = l.trim().split(/\s+/);
      if ((f[0] === "cpu" || f[0] === "gpu") && sensors[f[0]] === undefined && f[1]) sensors[f[0]] = Number(f[1]) / 1000;
      else if (f[0] === "busy" && !sensors.busy) sensors.busy = { busy: Number(f[1]), vramUsed: Number(f[2]), vramTotal: Number(f[3]) };
    }
    return sensors;
  }

  function sampleExtras(text: string): void {
    const part = text.split("@@\n");
    const sensors = root.sensorsOf(part[2] ?? "");
    root.cpuTemp = sensors.cpu ?? null;
    root.gpu = sensors.busy ? Object.assign({ temp: sensors.gpu ?? null }, sensors.busy) : null;
    const iface = SysInfo.defaultIface(part[1] ?? "");
    const c = SysInfo.net(part[0] ?? "", iface);
    const now = c ? { rx: c.rx, tx: c.tx, t: Date.now() } : null;
    const r = now && root._barNet && root._barNet.iface === iface ? SysInfo.rate(root._barNet, now) : null;
    root._barNet = now ? Object.assign({ iface }, now) : null;
    root.rx = r ? r.rx : null;
    root.tx = r ? r.tx : null;
  }

  function sampleDetail(text: string): void {
    const part = text.split("@@\n");
    const sensors = root.sensorsOf(part[5] ?? "");
    const iface = SysInfo.defaultIface(part[3] ?? "");
    const c = SysInfo.net(part[2] ?? "", iface);
    const now = c ? { rx: c.rx, tx: c.tx, t: Date.now() } : null;
    const r = now && root._net && root._net.iface === iface ? SysInfo.rate(root._net, now) : null;
    if (now) root._net = Object.assign({ iface }, now);
    const ipLine = (part[7] ?? "").split("\n").find(l => l.split(/\s+/)[0] === iface) ?? "";
    root.info = {
      load: SysInfo.load(part[0]),
      mem: SysInfo.mem(part[1] ?? ""),
      uptime: SysInfo.uptime(part[4] ?? ""),
      cpuTemp: sensors.cpu ?? null,
      gpu: sensors.busy ? Object.assign({ temp: sensors.gpu ?? null }, sensors.busy) : null,
      disks: SysInfo.disks(part[6] ?? ""),
      iface, ip: (ipLine.match(/(\d+\.\d+\.\d+\.\d+)/) ?? ["", ""])[1],
      rx: r ? r.rx : null, tx: r ? r.tx : null,
      threads: root.threads,
    };
    if (!r && root.detail > 0) again.restart();  // first sample: rates need a second one, soon
  }
  property int threads: 0

  Timer { id: again; interval: 1000; onTriggered: if (!probe.running) probe.running = true }
  // CPU and GPU temperatures and GPU load, one "cpu|gpu|busy ..." line each.
  readonly property string sensorsSh: `
      for d in /sys/class/hwmon/hwmon*; do
        case $(cat "$d/name") in
          coretemp|k10temp|zenpower) echo "cpu $(cat "$d/temp1_input")" ;;
          amdgpu) echo "gpu $(cat "$d/temp1_input" 2>/dev/null)" ;;
        esac
      done
      for c in /sys/class/drm/card*/device; do
        [ -r "$c/gpu_busy_percent" ] && echo "busy $(cat "$c/gpu_busy_percent") $(cat "$c/mem_info_vram_used") $(cat "$c/mem_info_vram_total")" && break
      done`
  Process {
    id: extrasProbe
    command: ["sh", "-c", `cat /proc/net/dev; echo @@; ip route show default; echo @@; ${root.sensorsSh}`]
    stdout: StdioCollector { onStreamFinished: root.sampleExtras(text) }
  }
  Process {
    id: probe
    command: ["sh", "-c", `
      cat /proc/loadavg; echo @@; cat /proc/meminfo; echo @@; cat /proc/net/dev; echo @@
      ip route show default; echo @@; cat /proc/uptime; echo @@
      ${root.sensorsSh}; echo @@
      timeout 2 df -l -B1 --output=source,fstype,size,used,avail,target -x tmpfs -x devtmpfs -x efivarfs -x overlay -x squashfs 2>/dev/null; echo @@
      ip -br -4 addr`]
    stdout: StdioCollector { onStreamFinished: root.sampleDetail(text) }
  }

  function sampleCpu(text: string): void {
    const f = text.split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
    const idle = f[3] + (f[4] || 0);
    const total = f.reduce((a, b) => a + b, 0);
    if (root._prev) {
      const dt = total - root._prev.total;
      if (dt > 0) {
        root.cpu = Math.max(0, Math.min(100, 100 * (1 - (idle - root._prev.idle) / dt)));
        root.cpuHistory = root.cpuHistory.concat([root.cpu]).slice(-5);
        root.cpuLong = root.cpuLong.concat([root.cpu]).slice(-30);
      }
    }
    root._prev = { idle, total };
    if (!root.threads) root.threads = text.split("\n").filter(l => /^cpu\d/.test(l)).length;
  }

  function sampleMem(text: string): void {
    const m = SysInfo.mem(text);
    if (m.total > 0) {
      root.mem = 100 * m.used / m.total;
      root.memHistory = root.memHistory.concat([root.mem]).slice(-5);
    }
    root.swap = m.swapTotal > 0 ? 100 * m.swapUsed / m.swapTotal : -1;
  }

  FileView { id: stat; path: "/proc/stat"; onLoaded: root.sampleCpu(text()) }
  FileView { id: meminfo; path: "/proc/meminfo"; onLoaded: root.sampleMem(text()) }

  Timer {
    interval: 2000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      stat.reload(); meminfo.reload();
      if (root.detail > 0 && !probe.running) probe.running = true;
      if (root.extras > 0 && !extrasProbe.running) extrasProbe.running = true;
    }
  }
}
