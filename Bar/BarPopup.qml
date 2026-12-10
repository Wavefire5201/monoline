import QtQuick
import Quickshell
import qs.Theme
import qs.Widgets

// A popup standing on the bar over a segment (system, ai usage, privacy): left edge in line with the
// segment, bottom border on the bar's hairline. It fades and rises a few pixels as it opens. Which one
// is open is the bar's choice (Bar.popup), so they never overlap.
PopupWindow {
  id: root
  required property var barWindow
  required property Item anchorItem
  property bool open: false
  property alias title: box.title
  property alias accent: box.accent
  property alias padding: box.padding
  default property alias content: box.content
  readonly property bool hovered: hover.hovered

  onOpenChanged: {
    if (!open) return;
    anchor.rect.x = Math.round(anchorItem.mapToItem(null, 0, 0).x);
    anchor.rect.y = 1;
    intro.restart();
  }

  visible: open
  color: "transparent"
  implicitWidth: box.implicitWidth
  implicitHeight: box.implicitHeight
  anchor.window: barWindow
  anchor.rect.width: 1 // qmllint disable unqualified
  anchor.rect.height: 1
  anchor.edges: Edges.Top | Edges.Left
  anchor.gravity: Edges.Top | Edges.Right
  anchor.adjustment: PopupAdjustment.Slide

  HoverHandler { id: hover }

  HBox {
    id: box
    width: parent.width
    padding: Theme.px(10)
    property real rise: 0
    transform: Translate { y: box.rise }
    ParallelAnimation {
      id: intro
      NumberAnimation { target: box; property: "opacity"; from: 0; to: 1; duration: Theme.anim; easing.type: Easing.OutCubic }
      NumberAnimation { target: box; property: "rise"; from: Theme.px(6); to: 0; duration: Theme.anim; easing.type: Easing.OutCubic }
    }
  }
}
