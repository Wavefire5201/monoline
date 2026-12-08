import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Theme
import qs.Services
import qs.Widgets

// Notification history, under the bar on the right. Esc or a click elsewhere closes;
// [c] clears, [n] toggles do-not-disturb.
PanelWindow {
  id: root
  readonly property bool open: Notifs.historyOpen
  screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
  anchors { top: true; right: true }
  margins { top: 10; right: 10 }
  implicitWidth: 420
  implicitHeight: box.implicitHeight
  visible: open
  color: "transparent"
  exclusionMode: ExclusionMode.Normal  // sit below the bar
  WlrLayershell.namespace: "hairline-history"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

  onOpenChanged: if (open) Notifs.markRead()

  HyprlandFocusGrab {
    windows: [root]
    active: root.open
    onCleared: Notifs.historyOpen = false
  }

  HBox {
    id: box
    width: parent.width
    title: `notifications · ${Notifs.list.length}`
    focus: true
    Keys.onPressed: e => {
      if (e.key === Qt.Key_Escape) Notifs.historyOpen = false;
      else if (e.text === "c") Notifs.clear();
      else if (e.text === "n") Notifs.dnd = !Notifs.dnd;
      else return;
      e.accepted = true;
    }

    Column {
      width: parent.width
      spacing: 10

      Row {
        spacing: 14
        T {
          text: "[c] clear"
          color: clr.containsMouse ? Theme.fg : Theme.dim
          MouseArea { id: clr; anchors.fill: parent; hoverEnabled: true; onClicked: Notifs.clear() }
        }
        T {
          text: `[n] dnd ${Notifs.dnd ? "on" : "off"}`
          color: Notifs.dnd ? Theme.yellow : dnd.containsMouse ? Theme.fg : Theme.dim
          MouseArea { id: dnd; anchors.fill: parent; hoverEnabled: true; onClicked: Notifs.dnd = !Notifs.dnd }
        }
      }

      T {
        visible: Notifs.list.length === 0
        text: "nothing here"
        color: Theme.faint
      }

      ListView {
        id: lv
        width: parent.width
        height: Math.min(contentHeight, (root.screen?.height ?? 1440) * 0.7)
        visible: count > 0
        clip: true
        spacing: 12
        boundsBehavior: Flickable.StopAtBounds
        model: Notifs.list
        delegate: NotifCard {
          required property var modelData
          n: modelData
          width: lv.width
          maxLines: 8
        }
      }
    }
  }
}
