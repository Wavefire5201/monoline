import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets
import "../Helpers/Fmt.js" as Fmt

// "bt" while the adapter is on, with the connected device and its battery ("bt wh-1000 80%").
// Hidden while off. Click lists the bluetooth commands in the launcher.
Seg {
  id: seg
  interactive: true
  visible: Bt.on
  signal openCommands()
  onClicked: seg.openCommands()
  readonly property var dev: Bt.connected[0] ?? null

  T { text: "bt"; color: Theme.aqua }
  T { visible: !!seg.dev; text: " " + Fmt.elide((seg.dev?.name ?? "").toLowerCase(), 16) }
  T {
    visible: !!seg.dev?.batteryAvailable
    text: " " + Math.round((seg.dev?.battery ?? 0) * 100) + "%"
    color: (seg.dev?.battery ?? 1) < 0.2 ? Theme.red : Theme.dim
  }
}
