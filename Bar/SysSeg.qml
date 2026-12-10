import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets
import "../Helpers/Fmt.js" as Fmt
import "../Helpers/SysInfo.js" as SysInfo

// "cpu ▂▃▂▅▂ 9%  mem 41%", plus gpu, cpu temperature, swap and network when switched on (bar menu,
// sys actions). Hover for the system overview (disks, load, gpu, network); click pins it.
Seg {
  id: seg
  required property var barWindow
  readonly property alias overview: pop
  interactive: true
  property bool pinned: false
  onClicked: { pinned = !pinned; pop.open = pinned || hovered; }

  // Open after a short hover; close a moment after the pointer leaves both the segment and the popup.
  readonly property bool inside: hovered || pop.hovered
  onInsideChanged: if (inside) { leave.stop(); if (!pop.open) enter.restart(); } else { enter.stop(); leave.restart(); }
  Timer { id: enter; interval: 200; onTriggered: pop.open = true }
  Timer { id: leave; interval: 300; onTriggered: if (!seg.pinned) pop.open = false }
  SysPopup { id: pop; barWindow: seg.barWindow; anchorItem: seg }

  function on(key: string): bool { return Settings.segmentOption("sys", key); }
  // gpu, temperature and network need the extra sampler; it runs while any of them is shown.
  readonly property bool extras: on("gpu") || on("temp") || on("net")
  onExtrasChanged: Sys.extras += extras ? 1 : -1
  Component.onCompleted: if (extras) Sys.extras++
  Component.onDestruction: if (extras) Sys.extras--

  // [[text, colour], ...]: label runs dim, graphs aqua, values in the text colour.
  readonly property var parts: {
    const out = [];
    const item = (label, graph, value) => {
      out.push([(out.length ? "  " : "") + label + " ", Theme.dim]);
      if (graph) out.push([graph + " ", Theme.aqua]);
      out.push([value, Theme.fg]);
    };
    if (on("cpu")) item("cpu", on("cpuGraph") ? Fmt.spark(Sys.cpuHistory) : "", Math.round(Sys.cpu) + "%");
    if (on("mem")) item("mem", on("memGraph") ? Fmt.spark(Sys.memHistory) : "", Math.round(Sys.mem) + "%");
    if (on("gpu") && Sys.gpu) item("gpu", "", Math.round(Sys.gpu.busy) + "%");
    if (on("temp") && Sys.cpuTemp !== null) item("temp", "", Math.round(Sys.cpuTemp) + "°");
    if (on("swap") && Sys.swap >= 0) item("swap", "", Math.round(Sys.swap) + "%");
    if (on("net") && Sys.rx !== null) item("net", "", "↓" + SysInfo.bytes(Sys.rx) + " ↑" + SysInfo.bytes(Sys.tx));
    if (!out.length) out.push(["sys", Theme.dim]);
    return out;
  }
  readonly property string text: parts.map(p => p[0]).join("")

  Repeater {
    model: seg.parts
    T { required property var modelData; text: modelData[0]; color: modelData[1] }
  }
}
