pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.Theme
import qs.Services
import qs.Widgets
import "../Helpers/Fmt.js" as Fmt
import "../Helpers/SysInfo.js" as SysInfo

// System overview above the cpu/mem segment: cpu (1 min sparkline, temp), load, gpu, memory, swap, every
// local disk and the default network interface. Details are sampled only while it is open.
PopupWindow {
  id: root
  required property var barWindow
  required property Item anchorItem
  property bool open: false
  readonly property bool hovered: hover.hovered
  readonly property var i: Sys.info

  onOpenChanged: {
    if (open) {
      anchor.rect.x = Math.round(anchorItem.mapToItem(null, 0, 0).x);
      anchor.rect.y = 1;
      Sys.detail++;
    } else Sys.detail--;
  }

  visible: open
  color: "transparent"
  implicitWidth: box.implicitWidth
  implicitHeight: box.implicitHeight
  anchor.window: barWindow
  anchor.rect.width: 1 // qmllint disable unqualified
  anchor.rect.height: 1
  anchor.edges: Edges.Top | Edges.Left
  anchor.gravity: Edges.Top | Edges.Right
  anchor.adjustment: PopupAdjustment.Slide

  // Fill colour by how full: green, yellow over 75%, red over 90%.
  function level(f: real): color { return f > 0.9 ? Theme.red : f > 0.75 ? Theme.yellow : Theme.green; }
  function bar(f: real): var { const m = Fmt.meter(f, 10); return [[m.on, level(f)], [m.off, Theme.faint]]; }
  function pctOf(f: real): string { return (" " + Math.round(f * 100)).slice(-3) + "%"; }
  function temp(t): string { return t === null || t === undefined ? "" : ` · ${Math.round(t)}°`; }
  function rate(b): string { return b === null || b === undefined ? "…" : SysInfo.bytes(b) + "/s"; }

  // Rows: {k: label, s: [[text, colour], ...]} or {rule: label}.
  readonly property var rows: {
    const i = root.i, out = [];
    // 30 samples = 1 min; not yet sampled shows as a faint baseline.
    out.push({ k: "cpu", s: [["▁".repeat(Math.max(0, 30 - Sys.cpuLong.length)), Theme.faint], [Fmt.spark(Sys.cpuLong), Theme.aqua],
                             [root.pctOf(Sys.cpu / 100), Theme.fg],
                             [root.temp(i?.cpuTemp), Theme.dim]] });
    if (i) {
      out.push({ k: "load", s: [[i.load.map(n => n.toFixed(2)).join("  "), Theme.fg], [` · ${i.threads} threads`, Theme.dim]] });
      if (i.gpu) out.push({ k: "gpu", s: root.bar(i.gpu.busy / 100).concat([[root.pctOf(i.gpu.busy / 100), Theme.fg],
                    [`${root.temp(i.gpu.temp)} · vram ${SysInfo.bytes(i.gpu.vramUsed)} / ${SysInfo.bytes(i.gpu.vramTotal)}`, Theme.dim]]) });
      const m = i.mem;
      out.push({ k: "mem", s: root.bar(m.used / m.total).concat([[root.pctOf(m.used / m.total), Theme.fg],
                    [` · ${SysInfo.bytes(m.used)} / ${SysInfo.bytes(m.total)}`, Theme.dim]]) });
      if (m.swapTotal > 0) out.push({ k: "swap", s: root.bar(m.swapUsed / m.swapTotal).concat([[root.pctOf(m.swapUsed / m.swapTotal), Theme.fg],
                    [` · ${SysInfo.bytes(m.swapUsed)} / ${SysInfo.bytes(m.swapTotal)}`, Theme.dim]]) });
      out.push({ rule: "disks" });
      const w = Math.max(...i.disks.map(d => d.mount.length), 4);
      for (const d of i.disks)
        out.push({ k: "", s: [[d.mount.padEnd(w + 2, " "), Theme.fg]].concat(root.bar(d.used / d.size),
                    [[root.pctOf(d.used / d.size), Theme.fg], [` · ${SysInfo.bytes(d.size - d.used)} free`, Theme.dim]]) });
      if (i.iface) {
        out.push({ rule: `net · ${i.iface}${i.ip ? " · " + i.ip : ""}` });
        out.push({ k: "", s: [["↓ ", Theme.green], [root.rate(i.rx).padEnd(12, " "), Theme.fg], ["↑ ", Theme.aqua], [root.rate(i.tx), Theme.fg]] });
      }
    }
    return out;
  }

  HoverHandler { id: hover }

  HBox {
    id: box
    title: root.i ? `system · up ${root.i.uptime}` : "system"
    padding: Theme.px(14)

    Column {
      spacing: Theme.px(4)
      Repeater {
        model: root.rows
        Row {
          id: line
          required property var modelData
          T {
            visible: !line.modelData.rule && line.modelData.k !== ""
            width: Math.round(Theme.size * 0.6 * 6)
            text: line.modelData.k ?? ""
            color: Theme.dim
          }
          T {
            visible: !!line.modelData.rule
            topPadding: Theme.px(6)
            text: line.modelData.rule ?? ""
            color: Theme.dim
          }
          Repeater {
            model: line.modelData.s ?? []
            T { required property var modelData; text: modelData[0]; color: modelData[1] }
          }
        }
      }
    }
  }
}
