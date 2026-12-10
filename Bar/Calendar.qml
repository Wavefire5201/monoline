pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Theme
import qs.Widgets
import "../Helpers/Fmt.js" as Fmt

// Month calendar above the clock, flush on the bar's top hairline. ISO weeks down the left, today as a
// green block (like the active workspace), weekends dim, other months faint. Wheel, ‹ › or ←/→ change month;
// "today" (t) jumps back. A click elsewhere or Esc closes it.
PopupWindow {
  id: root
  required property var barWindow
  required property Item anchorItem
  property bool open: false
  property date now: new Date()
  property int year: now.getFullYear()
  property int month: now.getMonth()
  readonly property bool thisMonth: year === now.getFullYear() && month === now.getMonth()
  readonly property var grid: Fmt.monthGrid(year, month)
  readonly property int cell: Math.round(Theme.size * 0.6 * 2) + Theme.px(10)  // two digits + air

  function shift(n: int): void {
    const d = new Date(year, month + n, 1);
    year = d.getFullYear(); month = d.getMonth();
  }
  function reset(): void { now = new Date(); year = now.getFullYear(); month = now.getMonth(); }
  // Open is the bar's popup slot ("calendar"), so it never shows beside another bar popup.
  function toggle(): void { barWindow.pin("calendar"); }
  function close(): void { barWindow.closePopup("calendar"); }
  onOpenChanged: {
    // Hidden a couple of frames before it unmaps, so Hyprland's fade-out never shows under the next popup.
    box.opacity = open ? 1 : 0;
    if (!open) { unmap.restart(); return; }
    unmap.stop();
    reset();
    // Right edge in line with the end of the clock text; the bottom border lies on the bar's hairline.
    anchor.rect.x = Math.round(anchorItem.mapToItem(null, anchorItem.width, 0).x) - Theme.pad;
    anchor.rect.y = 1;
  }

  Timer { id: unmap; interval: 50 }
  visible: open || unmap.running
  color: "transparent"
  implicitWidth: box.implicitWidth
  implicitHeight: box.implicitHeight
  anchor.window: barWindow
  anchor.rect.width: 1 // qmllint disable unqualified
  anchor.rect.height: 1
  anchor.edges: Edges.Top | Edges.Left
  anchor.gravity: Edges.Top | Edges.Left
  anchor.adjustment: PopupAdjustment.Slide

  HyprlandFocusGrab {
    windows: [root, root.barWindow]
    active: root.open
    onCleared: root.close()
  }

  HBox {
    id: box
    title: Fmt.monthName(root.year, root.month)
    padding: Theme.px(14)
    focus: true
    Keys.onPressed: e => {
      if (e.key === Qt.Key_Escape) root.close();
      else if (e.key === Qt.Key_Left || e.key === Qt.Key_PageUp) root.shift(-1);
      else if (e.key === Qt.Key_Right || e.key === Qt.Key_PageDown) root.shift(1);
      else if (e.key === Qt.Key_T || e.key === Qt.Key_Home) root.reset();
      else return;
      e.accepted = true;
    }

    // One month per 120 units (a classic notch); hi-res wheels and touchpads send smaller steps.
    WheelHandler {
      property real acc: 0
      onWheel: e => {
        acc += e.angleDelta.y;
        const n = acc > 0 ? Math.floor(acc / 120) : Math.ceil(acc / 120);
        if (n !== 0) { acc -= n * 120; root.shift(-n); }
      }
    }

    Column {
      spacing: Theme.px(4)

      // Header: weekday initials, then month nav on the right.
      Row {
        T { width: root.cell; text: "wk"; color: Theme.faint }
        Repeater {
          model: ["mo", "tu", "we", "th", "fr", "sa", "su"]
          T { required property string modelData; required property int index
              width: root.cell; horizontalAlignment: Text.AlignHCenter
              text: modelData; color: index >= 5 ? Theme.faint : Theme.dim }
        }
      }

      Repeater {
        model: root.grid
        Row {
          id: week
          required property var modelData
          T { width: root.cell; height: Math.round(root.cell * 0.72); text: String(week.modelData.week); color: Theme.faint }
          Repeater {
            model: week.modelData.days
            Item {
              id: day
              required property var modelData
              required property int index
              readonly property bool today: modelData.off === 0 && root.thisMonth && modelData.d === root.now.getDate()
              width: root.cell
              height: Math.round(root.cell * 0.72)
              Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                color: day.today ? Theme.green : (hover.hovered ? Theme.sel : "transparent")
              }
              T {
                anchors.centerIn: parent
                text: String(day.modelData.d)
                color: day.today ? Theme.bg
                     : day.modelData.off !== 0 ? Theme.faint
                     : day.index >= 5 ? Theme.dim : Theme.fg
              }
              HoverHandler { id: hover }
            }
          }
        }
      }

      Dashes { span: root.cell * 8 }

      Item {
        width: root.cell * 8
        height: footL.implicitHeight
        T {
          id: footL
          text: `w${Fmt.isoWeek(root.now)} · day ${Fmt.dayOfYear(root.now)}`
          color: Theme.dim
        }
        Row {
          anchors.right: parent.right
          spacing: Theme.px(12)
          T {
            visible: !root.thisMonth
            text: "today"; color: Theme.green
            TapHandler { onTapped: root.reset() }
          }
          T { text: "‹"; color: Theme.aqua; TapHandler { onTapped: root.shift(-1) } }
          T { text: "›"; color: Theme.aqua; TapHandler { onTapped: root.shift(1) } }
        }
      }
    }
  }
}
