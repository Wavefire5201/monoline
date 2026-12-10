pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs.Theme

// Tray drawer. Collapsed, each tray item is a 4 px dot. Hover (or click to pin) and the drawer opens to
// the left: the dots light up green, then fan out one by one from the right, each growing into its
// icon as it lands, while a green hairline sweeps along the bar's top edge over the new width. Pinned,
// the hairline stays lit. Leaving collapses it the other way round, leftmost first.
Item {
  id: drawer
  required property var barWindow

  readonly property int count: SystemTray.items.values.length
  property bool pinned: false
  property bool hoverHold: false
  readonly property bool open: pinned || hoverHold || menu.visible

  readonly property int icon: Theme.px(16)
  readonly property int gap: Theme.px(10)
  readonly property int dot: 4  // even, so it centres exactly on the bar
  readonly property int dotGap: Theme.px(4)
  readonly property real dotsW: count * dot + Math.max(0, count - 1) * dotGap
  readonly property real iconsW: count * icon + Math.max(0, count - 1) * gap

  property real w: 0      // 0 = dots, 1 = icons
  property real sweep: 0  // hairline over the drawer, 0 → 1 from the right
  property real glow: 0   // hairline opacity

  visible: count > 0
  implicitHeight: Theme.barHeight
  implicitWidth: Math.round(Theme.pad * 2 + dotsW + (iconsW - dotsW) * w)

  function toggle(): void { pinned = !pinned; }
  function snapshot(): var { return { open, pinned, w: Math.round(w * 100) / 100, count }; }

  onOpenChanged: {
    widthAnim.stop(); sweepAnim.stop();
    widthAnim.to = open ? 1 : 0;
    widthAnim.duration = open ? 240 : 170;
    widthAnim.easing.type = open ? Easing.OutCubic : Easing.InOutCubic;
    widthAnim.start();
    if (open) sweepAnim.start(); else { fade.stop(); sweep = 0; glow = 0; }
  }
  onPinnedChanged: if (pinned) { fade.stop(); glow = 1; } else if (open) fade.restart()

  NumberAnimation { id: widthAnim; target: drawer; property: "w" }
  SequentialAnimation {
    id: sweepAnim
    ScriptAction { script: { drawer.sweep = 0; drawer.glow = 1; } }
    PauseAnimation { duration: 60 }
    NumberAnimation { target: drawer; property: "sweep"; to: 1; duration: 320; easing.type: Easing.OutCubic }
    ScriptAction { script: if (!drawer.pinned) fade.restart(); }
  }
  NumberAnimation { id: fade; target: drawer; property: "glow"; to: 0; duration: 500; easing.type: Easing.InQuad }

  HoverHandler {
    onHoveredChanged: if (hovered) { leave.stop(); drawer.hoverHold = true; } else leave.restart()
  }
  Timer { id: leave; interval: 350; onTriggered: drawer.hoverHold = false }

  // A click on the drawer itself (not on an icon) pins or unpins it.
  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: drawer.toggle()
  }

  // Dividers, set by Group from the tray's side (as for Seg).
  property bool lineLeft: false
  property bool lineRight: false
  Rectangle { visible: drawer.lineLeft; width: 1; height: parent.height; color: Theme.line2 }
  Rectangle { visible: drawer.lineRight; anchors.right: parent.right; width: 1; height: parent.height; color: Theme.line2 }

  // The sweep lies on the bar's top hairline (the content row starts 1 px below it).
  Rectangle {
    y: -1
    x: drawer.width - width
    width: Math.round(drawer.width * drawer.sweep)
    height: 1
    color: Theme.green
    opacity: drawer.glow
  }

  // A tray menu holds the bar's popup slot while it shows; another popup taking the slot closes it.
  QsMenuAnchor {
    id: menu
    onOpened: { drawer.barWindow.popup = "tray"; drawer.barWindow.pinned = true; }
    onClosed: drawer.barWindow.closePopup("tray")
    anchor.window: drawer.barWindow
    anchor.edges: Edges.Top // qmllint disable incompatible-type
    anchor.gravity: Edges.Top // qmllint disable incompatible-type
  }

  Connections {
    target: drawer.barWindow
    function onPopupChanged() { if (drawer.barWindow.popup !== "tray" && menu.visible) menu.close(); }
  }

  Repeater {
    model: SystemTray.items
    delegate: Item {
      id: it
      required property var modelData
      required property int index
      readonly property int fromRight: drawer.count - 1 - index
      property real t: 0
      readonly property real fade: Math.min(1, Math.max(0, (t - 0.25) / 0.5))
      readonly property real side: drawer.dot + (drawer.icon - drawer.dot) * t

      width: side
      height: side
      y: Math.round((drawer.height - height) / 2)
      x: Math.round(drawer.width - Theme.pad
         - (fromRight * (drawer.dot + drawer.dotGap) + drawer.dot) * (1 - t)
         - (fromRight * (drawer.icon + drawer.gap) + drawer.icon) * t)

      Connections {
        target: drawer
        function onOpenChanged() {
          (drawer.open ? shrink : grow).stop();
          (drawer.open ? grow : shrink).start();
        }
      }
      SequentialAnimation {
        id: grow
        PauseAnimation { duration: 90 + it.fromRight * 32 }  // dots light first, then fan out from the right
        NumberAnimation { target: it; property: "t"; to: 1; duration: 260; easing.type: Easing.OutQuint }
      }
      SequentialAnimation {
        id: shrink
        PauseAnimation { duration: it.index * 16 }  // leftmost (furthest out) heads home first
        NumberAnimation { target: it; property: "t"; to: 0; duration: 160; easing.type: Easing.InCubic }
      }

      Rectangle {
        anchors.centerIn: parent
        width: drawer.dot
        height: drawer.dot
        color: drawer.open ? Theme.green : Theme.dim
        opacity: 1 - it.fade
        Behavior on color { ColorAnimation { duration: 80 } }
      }
      IconImage {
        anchors.centerIn: parent
        implicitSize: drawer.icon
        source: it.modelData.icon
        visible: it.t > 0.01
        scale: 0.35 + 0.65 * it.t
        opacity: it.fade * (area.containsMouse ? 1 : 0.75)
      }
      // Hover mark on the top hairline, above the icon.
      Rectangle {
        y: -it.y - 1
        anchors.horizontalCenter: parent.horizontalCenter
        width: drawer.icon + Theme.px(4)
        height: 1
        color: Theme.green
        visible: area.containsMouse && it.t > 0.9
      }
      MouseArea {
        id: area
        anchors.fill: parent
        anchors.margins: -Math.round(drawer.gap / 2)
        enabled: it.t > 0.9
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => {
          const item = it.modelData;
          if (e.button === Qt.MiddleButton) item.secondaryActivate();
          else if (e.button === Qt.RightButton || item.onlyMenu) {
            if (!item.hasMenu) return;
            const p = it.mapToItem(null, 0, 0);
            menu.menu = item.menu;
            menu.anchor.rect.x = Math.round(p.x);
            menu.anchor.rect.y = 0;
            menu.anchor.rect.width = Math.round(it.width);
            menu.anchor.rect.height = 1;
            menu.open();
          } else item.activate();
        }
        onWheel: w => it.modelData.scroll(w.angleDelta.y, false)
      }
    }
  }
}
