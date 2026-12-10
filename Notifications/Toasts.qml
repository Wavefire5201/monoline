pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Theme
import qs.Services

// Toasts, top-right of the focused screen, newest on top. Each leaves after Notifs.timeout(n);
// critical ones stay. Under DND only critical toasts show; everything still lands in history.
// A toast slides in from the right and out again, and the rest glide into place. The window keeps
// one height while any toast shows (input masked to the toasts), so nothing resizes mid-animation.
PanelWindow {
  id: root
  screen: Wm.focusedScreen
  anchors { top: true; right: true }
  margins { top: 10; right: 10 }
  implicitWidth: Theme.px(380)
  implicitHeight: Math.round((root.screen?.height ?? 1440) * 0.8) // qmllint disable redundant-optional-chaining
  // Stays up while the last toast animates out.
  visible: (shown.count > 0 || linger.running) && !Notifs.historyOpen
  color: "transparent"
  exclusionMode: ExclusionMode.Normal  // sit below the bar
  WlrLayershell.namespace: "monoline-toasts"
  WlrLayershell.layer: WlrLayer.Overlay
  mask: Region { item: lv }

  ListModel { id: shown }
  Connections {
    target: shown
    function onCountChanged() { if (shown.count === 0) linger.restart(); }
  }
  Timer { id: linger; interval: Theme.anim + 60 }

  property var hooked: ({})  // notification id -> closed already connected
  function remove(n): void {
    for (let i = 0; i < shown.count; i++)
      if (shown.get(i).n === n) { shown.remove(i); return; }
  }
  // Test hooks: act on the newest toast as if its action was clicked; its actions row.
  function invoke(key: string): bool { return shown.count > 0 && (lv.itemAtIndex(0)?.invoke(key) ?? false); }
  function actions(): string { return lv.itemAtIndex(0)?.actionText ?? ""; }
  function list(): var {
    const out = [];
    for (let i = 0; i < shown.count; i++) out.push(shown.get(i).n.summary);
    return out;
  }

  Connections {
    target: Notifs
    function onArrived(n) {
      if (Notifs.dnd && !Notifs.critical(n)) return;
      // A replaced notification arrives again: back on top with a fresh timer, not a second toast.
      root.remove(n);
      shown.insert(0, { n });
      if (!root.hooked[n.id]) {
        root.hooked[n.id] = true;
        n.closed.connect(() => { root.remove(n); delete root.hooked[n.id]; });
      }
    }
  }

  ListView {
    id: lv
    width: parent.width
    height: contentHeight
    interactive: false
    spacing: Theme.px(8)
    model: shown
    add: Transition {
      ParallelAnimation {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.anim + 40; easing.type: Easing.OutCubic }
        NumberAnimation { property: "x"; from: Theme.px(48); to: 0; duration: Theme.anim + 40; easing.type: Easing.OutCubic }
      }
    }
    remove: Transition {
      ParallelAnimation {
        NumberAnimation { property: "opacity"; to: 0; duration: Theme.anim; easing.type: Easing.InCubic }
        NumberAnimation { property: "x"; to: Theme.px(48); duration: Theme.anim; easing.type: Easing.InCubic }
      }
    }
    displaced: Transition {
      NumberAnimation { properties: "x,y"; duration: Theme.anim + 40; easing.type: Easing.OutCubic }
      NumberAnimation { property: "opacity"; to: 1; duration: Theme.anim }
    }
    delegate: NotifCard {
      id: toast
      required property var model
      n: model.n
      width: lv.width
      onDone: root.remove(n)
      Timer {
        interval: Notifs.timeout(toast.n)
        running: interval > 0 && !hover.hovered
        onTriggered: root.remove(toast.n)
      }
      HoverHandler { id: hover }
    }
  }
}
