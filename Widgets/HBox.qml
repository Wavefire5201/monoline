import QtQuick
import qs.Theme

// The B box: 1px accent border with the title cut into the top edge ("── vesktop · now ──").
Item {
  id: root
  property string title: ""
  property color accent: Theme.green
  property color titleColor: accent
  property int padding: 12
  default property alias content: body.data
  readonly property real ttlHalf: Math.ceil(ttl.implicitHeight / 2)

  implicitWidth: body.implicitWidth + padding * 2
  implicitHeight: ttlHalf + body.implicitHeight + padding * 2

  Rectangle {
    id: frame
    anchors { fill: parent; topMargin: root.ttlHalf }
    color: Theme.bgAlpha
    border { width: 1; color: root.accent }
  }

  Rectangle {
    visible: root.title !== ""
    x: 14
    width: ttl.implicitWidth + 12
    height: ttl.implicitHeight
    color: Theme.bg
    T { id: ttl; anchors.centerIn: parent; text: root.title; color: root.titleColor }
  }

  Item {
    id: body
    x: root.padding
    y: root.ttlHalf + root.padding
    width: root.width - root.padding * 2
    height: root.height - y - root.padding
    implicitWidth: childrenRect.width
    implicitHeight: childrenRect.height
  }
}
