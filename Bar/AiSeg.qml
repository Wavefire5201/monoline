pragma ComponentBehavior: Bound
import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets

// "cl 36 cx 0 go 86" — labels purple, values yellow at medium and red at high/critical. Hover for each
// limit, its reset and pace; click refreshes.
Seg {
  id: seg
  required property var barWindow
  readonly property alias popup: pop
  interactive: true
  visible: Ai.active
  onClicked: Ai.refresh()

  // The bar opens it after a short hover and closes it once the pointer leaves the segment and the popup.
  readonly property bool inside: hovered || pop.hovered
  onInsideChanged: barWindow.hover("ai", inside)
  AiPopup { id: pop; barWindow: seg.barWindow; anchorItem: seg; open: seg.barWindow.popup === "ai" }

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
