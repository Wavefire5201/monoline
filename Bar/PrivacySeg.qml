import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets

// "● mic" — red while any app uses the mic, camera or screen capture; hover adds who: "● mic vesktop".
Seg {
  id: seg
  lineLeft: true
  visible: Privacy.any
  readonly property var parts: [["mic", Privacy.mic], ["cam", Privacy.cam], ["scr", Privacy.screen]].filter(p => p[1].length)
  readonly property bool expanded: hover.hovered
  readonly property string label: parts.map(p => seg.expanded ? p[0] + " " + p[1].join(",") : p[0]).join("  ")

  HoverHandler { id: hover }
  T { text: "● " + seg.label; color: Theme.red }
}
