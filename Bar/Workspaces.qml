pragma ComponentBehavior: Bound
import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets

// " 1  [2]  3 " — active is a green block, occupied is fg, empty is dim. A workspace whose window wants
// attention flashes orange a few times, then stays orange until you go there.
Seg {
  id: seg
  property var monitor: null
  // On a monitor without focus (several monitors), its active workspace is shaded, not green.
  readonly property bool focusedHere: !Wm.multi || !!monitor?.focused
  readonly property var ids: Wm.idsFor(monitor)
  readonly property int activeId: Wm.activeOn(monitor)
  padR: 0

  Repeater {
    model: seg.ids
    delegate: Item {
      id: ws
      required property int modelData
      readonly property bool active: seg.activeId === modelData
      readonly property bool occupied: Wm.occupied(modelData)
      readonly property bool urgent: Wm.urgent(modelData)
      property real flash: 0
      // The buttons are rebuilt when the list changes: one already urgent then stays lit, not flashing again.
      property bool built: false
      Component.onCompleted: { if (urgent) flash = 1; built = true; }
      onUrgentChanged: { if (!built) return; if (urgent) flashAnim.restart(); else { flashAnim.stop(); flash = 0; } }
      SequentialAnimation {
        id: flashAnim
        loops: 4
        NumberAnimation { target: ws; property: "flash"; to: 1; duration: 350; easing.type: Easing.OutQuad }
        NumberAnimation { target: ws; property: "flash"; to: 0.15; duration: 350; easing.type: Easing.InQuad }
        onFinished: if (ws.urgent) ws.flash = 1
      }
      width: label.implicitWidth
      height: Theme.barHeight

      Rectangle {
        anchors.centerIn: parent
        width: parent.width
        height: Theme.barHeight - 10  // even margins above and below
        color: ws.active && seg.focusedHere ? Theme.green : (hover.containsMouse || ws.active ? Theme.sel : "transparent")
        Behavior on color { ColorAnimation { duration: Theme.anim } }
      }
      Rectangle {
        anchors.centerIn: parent
        width: parent.width
        height: Theme.barHeight - 10
        color: Theme.orange
        opacity: ws.flash
      }
      T {
        id: label
        anchors.centerIn: parent
        text: ` ${ws.modelData} `
        color: ws.flash > 0.5 || (ws.active && seg.focusedHere) ? Theme.bg : ws.urgent ? Theme.orange : ws.active || ws.occupied ? Theme.fg : Theme.dim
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
