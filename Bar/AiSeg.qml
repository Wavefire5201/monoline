pragma ComponentBehavior: Bound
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
      id: provider
      required property var modelData
      required property int index
      T { text: (provider.index > 0 ? " " : "") + (Ai.labels[provider.modelData.id] ?? provider.modelData.id); color: Theme.purple }
      T {
        text: " " + provider.modelData.pct
        color: provider.modelData.className === "high" || provider.modelData.className === "critical" ? Theme.red
             : provider.modelData.className === "medium" ? Theme.yellow : Theme.fg
      }
    }
  }
}
