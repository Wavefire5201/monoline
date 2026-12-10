pragma ComponentBehavior: Bound
import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets

// " 1  [2]  3 " — active is a green block, occupied is fg, empty is dim.
Seg {
  id: seg
  property var monitor: null
  // On a monitor without focus (several monitors), its active workspace is outlined, not filled.
  readonly property bool focusedHere: !Wm.multi || !!monitor?.focused
  readonly property var ids: Wm.idsFor(monitor)
  readonly property int activeId: Wm.activeOn(monitor)
  lineRight: true
  padL: Theme.pad  // same air as the clock on the right end
  padR: 0

  Repeater {
    model: seg.ids
    delegate: Item {
      id: ws
      required property int modelData
      readonly property bool active: seg.activeId === modelData
      readonly property bool occupied: Wm.occupied(modelData)
      width: label.implicitWidth
      height: Theme.barHeight

      Rectangle {
        anchors.centerIn: parent
        width: parent.width
        height: Theme.barHeight - 10  // even margins above and below
        color: ws.active && seg.focusedHere ? Theme.green : (hover.containsMouse || ws.active ? Theme.sel : "transparent")
        Behavior on color { ColorAnimation { duration: Theme.anim } }
      }
      T {
        id: label
        anchors.centerIn: parent
        text: ` ${ws.modelData} `
        color: ws.active && seg.focusedHere ? Theme.bg : ws.active || ws.occupied ? Theme.fg : Theme.dim
      }
      MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Wm.focus(ws.modelData)
      }
    }
  }
}
