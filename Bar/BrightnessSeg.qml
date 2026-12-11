import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets

// "bri 40%": scroll to change, click for the brightness menu. Hidden without a backlight or a DDC
// monitor. Hovering reads the level again (at most every 10 s), in case the monitor's buttons moved it.
Seg {
  id: seg
  interactive: true
  visible: Brightness.available
  signal openMenu()
  onClicked: seg.openMenu()
  onScrolled: steps => Brightness.barStep(steps * 5)
  property real lastRead: Date.now()
  onHoveredChanged: if (hovered && Date.now() - lastRead > 10000) { lastRead = Date.now(); Brightness.refresh(); }

  T { text: "bri "; color: Theme.dim }
  T { text: Math.round(Brightness.level * 100) + "%" }
}
