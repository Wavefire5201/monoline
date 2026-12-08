import QtQuick
import Quickshell
import qs.Theme
import qs.Widgets
import "../Helpers/Fmt.js" as Fmt

// "mon 07 19:52" — date fg, time green.
Seg {
  id: seg
  lineLeft: true
  SystemClock { id: clock; precision: SystemClock.Minutes }
  readonly property string s: Fmt.clock(clock.date)
  T { text: seg.s.slice(0, 7) }
  T { text: seg.s.slice(7); color: Theme.green }
}
