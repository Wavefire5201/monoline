pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Theme
import qs.Services
import qs.Widgets

// Notification history, standing on the bar on the right (its bottom border lies on the bar hairline).
// One card is selected (newest at open; ↑↓ or j/k, or hover) and only it shows its [key] hints: its
// action letters run its actions, d dismisses it, Enter opens it. c clears everything (the cards leave
// one after another), n toggles do-not-disturb, Esc or a click elsewhere closes.
// The window keeps one height while open and only the box inside grows or shrinks (input is masked
// to the box), so clearing never resizes the surface mid-frame.
PanelWindow {
  id: root
  readonly property bool open: Notifs.historyOpen
  screen: Wm.focusedScreen
  anchors { bottom: true; right: true }
  margins { bottom: -1; right: Theme.pad }  // -1: overlap the bar's top hairline, as the calendar does
  implicitWidth: Theme.px(420)
  implicitHeight: Math.round((root.screen?.height ?? 1440) * 0.85) // qmllint disable redundant-optional-chaining
  visible: open
  color: "transparent"
  exclusionMode: ExclusionMode.Normal  // stand on the bar
  WlrLayershell.namespace: "monoline-history"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  mask: Region { item: box }

  property int sel: 0
  property bool clearing: false
  readonly property int count: Notifs.list.length
  onCountChanged: sel = Math.max(0, Math.min(sel, count - 1))
  onSelChanged: if (count > 0) lv.positionViewAtIndex(sel, ListView.Contain)
  onOpenChanged: if (open) { Notifs.markRead(); sel = 0; clearing = false; }

  function card(): var { return lv.itemAtIndex(root.sel); }
  function move(d: int): void { root.sel = Math.max(0, Math.min(root.count - 1, root.sel + d)); }
  // The cards slide out one after another, then the list empties.
  function clearAll(): void {
    if (root.count === 0 || root.clearing) return;
    root.clearing = true;
    clearTimer.interval = Theme.anim + Math.min(root.count, 8) * 35 + 40;
    clearTimer.restart();
  }
  Timer { id: clearTimer; onTriggered: { Notifs.clear(); root.clearing = false; } }
  // Test hook.
  function state(): var {
    const hinted = [];
    for (let i = 0; i < lv.count; i++) if (lv.itemAtIndex(i)?.keys) hinted.push(i);
    return { sel: root.sel, hinted, summaries: Notifs.list.map(n => n.summary) };
  }

  HyprlandFocusGrab {
    windows: [root]
    active: root.open
    onCleared: Notifs.historyOpen = false
  }

  HBox {
    id: box
    anchors.bottom: parent.bottom
    width: parent.width
    height: implicitHeight
    Behavior on height { NumberAnimation { duration: Theme.anim + 40; easing.type: Easing.OutCubic } }
    clip: true
    title: `notifications · ${Notifs.list.length}`
    focus: true
    Keys.onPressed: e => {
      if (e.key === Qt.Key_Escape) Notifs.historyOpen = false;
      else if (e.key === Qt.Key_Down || e.text === "j") root.move(1);
      else if (e.key === Qt.Key_Up || e.text === "k") root.move(-1);
      else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) root.card()?.activate();
      else if (e.text === "c") root.clearAll();
      else if (e.text === "n") Notifs.dnd = !Notifs.dnd;
      else if (!(e.text && root.card()?.invoke(e.text))) return;
      e.accepted = true;
    }

    trailing: [
      T {
        text: "[c] clear"
        color: clr.containsMouse ? Theme.fg : Theme.dim
        MouseArea { id: clr; anchors.fill: parent; hoverEnabled: true; onClicked: root.clearAll() }
      },
      T {
        text: `[n] dnd ${Notifs.dnd ? "on" : "off"}`
        color: Notifs.dnd ? Theme.yellow : dnd.containsMouse ? Theme.fg : Theme.dim
        MouseArea { id: dnd; anchors.fill: parent; hoverEnabled: true; onClicked: Notifs.dnd = !Notifs.dnd }
      }
    ]

    Column {
      width: parent.width
      spacing: Theme.px(10)

      T {
        visible: Notifs.list.length === 0
        text: "nothing here"
        color: Theme.faint
      }

      ListView {
        id: lv
        width: parent.width
        height: Math.min(contentHeight, root.height * 0.8)
        visible: count > 0
        clip: true
        spacing: Theme.px(12)
        boundsBehavior: Flickable.StopAtBounds
        model: Notifs.list
        delegate: NotifCard {
          id: card
          required property var modelData
          required property int index
          n: modelData
          width: lv.width
          maxLines: 8
          selected: index === root.sel
          keys: selected
          showActions: selected
          HoverHandler { onHoveredChanged: if (hovered && !root.clearing) root.sel = card.index }
          // Clearing: each card slides right and fades, a beat after the one above it.
          property real shift: 0
          transform: Translate { x: card.shift }
          states: State {
            when: root.clearing
            PropertyChanges { card.opacity: 0; card.shift: card.width * 0.35 }
          }
          transitions: Transition {
            SequentialAnimation {
              PauseAnimation { duration: Math.min(card.index, 8) * 35 }
              ParallelAnimation {
                NumberAnimation { property: "opacity"; duration: Theme.anim; easing.type: Easing.InCubic }
                NumberAnimation { property: "shift"; duration: Theme.anim; easing.type: Easing.InCubic }
              }
            }
          }
        }
      }
    }
  }
}
