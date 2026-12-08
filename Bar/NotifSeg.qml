import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets

// "3 msg" (aqua when unread, dim otherwise, "dnd" in yellow). Click opens history.
Seg {
  lineLeft: true
  interactive: true
  visible: Notifs.enabled
  signal openHistory()
  onClicked: openHistory()

  T { visible: Notifs.dnd; text: "dnd "; color: Theme.yellow }
  T { text: String(Notifs.list.length); color: Notifs.unread > 0 ? Theme.aqua : Theme.dim }
  T { text: " msg"; color: Theme.dim }
}
