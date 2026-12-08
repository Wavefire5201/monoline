import QtQuick
import qs.Theme

// One bar segment: padded row of text with a hairline on one side; hover tints it when interactive.
Item {
  id: seg

  default property alias content: row.data
  property bool lineLeft: false
  property bool lineRight: false
  property bool interactive: false
  property int padL: Theme.pad
  property int padR: Theme.pad
  readonly property alias hovered: mouse.containsMouse

  signal clicked(var event)
  signal scrolled(int steps)

  implicitWidth: row.implicitWidth + padL + padR
  implicitHeight: Theme.barHeight

  Rectangle {
    anchors.fill: parent
    color: Theme.sel
    opacity: seg.interactive && mouse.containsMouse ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Theme.anim } }
  }
  Rectangle { visible: seg.lineLeft; width: 1; height: parent.height; color: Theme.line2 }
  Rectangle { visible: seg.lineRight; anchors.right: parent.right; width: 1; height: parent.height; color: Theme.line2 }

  Row {
    id: row
    x: seg.padL
    height: parent.height
    spacing: 0
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    enabled: seg.interactive
    hoverEnabled: seg.interactive
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor
    onClicked: e => seg.clicked(e)
    onWheel: w => seg.scrolled(w.angleDelta.y > 0 ? 1 : -1)
  }
}
