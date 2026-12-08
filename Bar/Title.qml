import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets

// "kitty  claude ~/dev…" — app id dim, title fg, elided to maxWidth.
Row {
  id: root
  property real maxWidth: 600
  readonly property string titleText: Wm.title
  readonly property real textWidth: label.implicitWidth
  spacing: Theme.px(8)
  height: Theme.barHeight
  visible: Wm.title !== ""

  T { id: app; text: Wm.appId; color: Theme.dim; height: parent.height }
  T {
    id: label
    text: Wm.title
    height: parent.height
    width: Math.min(implicitWidth, Math.max(0, root.maxWidth - app.implicitWidth - root.spacing))
    elide: Text.ElideRight
  }
}
