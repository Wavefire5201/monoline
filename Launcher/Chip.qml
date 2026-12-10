import QtQuick
import qs.Theme
import qs.Widgets

// A boxed label: the palette look's mode chip and key hints.
Rectangle {
  property alias text: label.text
  implicitWidth: Math.max(Theme.px(22), label.implicitWidth + Theme.px(10))
  implicitHeight: Theme.px(20)
  color: "transparent"
  border { width: 1; color: Theme.line }
  T { id: label; anchors.centerIn: parent; color: Theme.fg; font.pixelSize: Theme.small }
}
