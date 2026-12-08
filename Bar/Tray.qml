import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs.Theme
import qs.Widgets

// Tray icons, dimmed until hovered (software renderer: no shader effects). Left click activates, right click opens the item's menu.
Seg {
  id: seg
  required property var barWindow
  lineLeft: true
  visible: SystemTray.items.values.length > 0

  Row {
    height: Theme.barHeight
    spacing: 8
    Repeater {
      model: SystemTray.items
      delegate: Item {
        id: it
        required property var modelData
        width: 15
        height: Theme.barHeight

        IconImage {
          id: icon
          anchors.centerIn: parent
          implicitSize: 15
          source: it.modelData.icon
          opacity: area.containsMouse ? 1 : 0.7
        }
        MouseArea {
          id: area
          anchors.fill: parent
          hoverEnabled: true
          acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
          cursorShape: Qt.PointingHandCursor
          onClicked: e => {
            const item = it.modelData;
            if (e.button === Qt.MiddleButton) item.secondaryActivate();
            else if (e.button === Qt.RightButton || item.onlyMenu) {
              const pos = it.mapToItem(null, 0, Theme.barHeight + 1);
              if (item.hasMenu) item.display(seg.barWindow, pos.x, pos.y);
            } else item.activate();
          }
          onWheel: w => it.modelData.scroll(w.angleDelta.y, false)
        }
      }
    }
  }
}
