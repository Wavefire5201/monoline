import QtQuick
import Quickshell
import qs.Theme
import qs.Services
import qs.Widgets
import "../Helpers/Fmt.js" as Fmt

// "mon 07 19:52" (or "7:52pm" with clock24 off) — date fg, time green. Click for the month calendar.
Seg {
  id: seg
  required property var barWindow
  readonly property alias calendar: cal
  interactive: true
  onClicked: cal.toggle()
  Calendar { id: cal; barWindow: seg.barWindow; anchorItem: seg; open: seg.barWindow.popup === "calendar" }
  SystemClock { id: clock; precision: SystemClock.Minutes }
  readonly property string s: Fmt.clock(clock.date, !Settings.clock24)
  T { text: seg.s.slice(0, 7) }
  T { text: seg.s.slice(7); color: Theme.green }
}
