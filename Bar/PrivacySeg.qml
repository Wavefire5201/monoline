import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets

// "● mic" — red while any app uses the mic, camera or screen capture ("● mic  cam"). Hover a moment
// (or click) for who: a popup lists the apps per kind, so the bar itself never widens.
Seg {
  id: seg
  required property var barWindow
  visible: Privacy.any
  interactive: true
  readonly property var parts: [["mic", Privacy.mic], ["cam", Privacy.cam], ["scr", Privacy.screen]].filter(p => p[1].length)
  readonly property string text: "● " + parts.map(p => p[0]).join("  ")
  readonly property alias popup: pop
  onClicked: barWindow.pin("privacy")

  readonly property bool inside: hovered || pop.hovered
  onInsideChanged: barWindow.hover("privacy", inside)
  // Nothing to show once the last stream stops.
  onVisibleChanged: if (!visible) barWindow.closePopup("privacy")

  T { text: seg.text; color: Theme.red }

  BarPopup {
    id: pop
    barWindow: seg.barWindow
    anchorItem: seg
    open: seg.barWindow.popup === "privacy" && seg.visible
    title: "recording"
    accent: Theme.red
    readonly property var rows: seg.parts.map(p => p[0] + "  " + p[1].join(", "))
    Column {
      spacing: Theme.px(2)
      Repeater {
        model: seg.parts
        Row {
          id: line
          required property var modelData
          T { text: line.modelData[0] + "  "; color: Theme.dim }
          T { text: line.modelData[1].join(", "); color: Theme.fg }
        }
      }
    }
  }
}
