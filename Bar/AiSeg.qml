import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets

// "cl 36 cx 0 go 86" — labels purple, values yellow at medium and red at high/critical. Click refreshes.
Seg {
  lineLeft: true
  interactive: true
  visible: Ai.active
  onClicked: Ai.refresh()

  Repeater {
    model: Ai.providers.filter(p => p.ok)
    delegate: Row {
      required property var modelData
      required property int index
      height: Theme.barHeight
      T { text: (index > 0 ? " " : "") + (Ai.labels[modelData.id] ?? modelData.id); color: Theme.purple }
      T {
        text: " " + modelData.pct
        color: modelData.className === "high" || modelData.className === "critical" ? Theme.red
             : modelData.className === "medium" ? Theme.yellow : Theme.fg
      }
    }
  }
}
