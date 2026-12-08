import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets
import "../Helpers/Fmt.js" as Fmt

// "cpu ▂▃▂▅▂ 9%  mem 41%". Hover for the system overview (disks, load, gpu, network); click pins it.
Seg {
  id: seg
  required property var barWindow
  readonly property alias overview: pop
  lineLeft: true
  interactive: true
  property bool pinned: false
  onClicked: { pinned = !pinned; pop.open = pinned || hovered; }

  // Open after a short hover; close a moment after the pointer leaves both the segment and the popup.
  readonly property bool inside: hovered || pop.hovered
  onInsideChanged: if (inside) { leave.stop(); if (!pop.open) enter.restart(); } else { enter.stop(); leave.restart(); }
  Timer { id: enter; interval: 200; onTriggered: pop.open = true }
  Timer { id: leave; interval: 300; onTriggered: if (!seg.pinned) pop.open = false }
  SysPopup { id: pop; barWindow: seg.barWindow; anchorItem: seg }

  T { text: "cpu "; color: Theme.dim }
  T { text: Fmt.spark(Sys.cpuHistory); color: Theme.aqua }
  T { text: " " + Math.round(Sys.cpu) + "%" }
  T { text: "  mem "; color: Theme.dim }
  T { text: Math.round(Sys.mem) + "%" }
}
