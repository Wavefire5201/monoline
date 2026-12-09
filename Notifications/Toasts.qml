import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import qs.Theme
import qs.Services

// Toasts, top-right of the focused screen, newest on top. Each leaves after Notifs.timeout(n);
// critical ones stay. Under DND only critical toasts show; everything still lands in history.
PanelWindow {
  id: root
  screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
  anchors { top: true; right: true }
  margins { top: 10; right: 10 }
  implicitWidth: Theme.px(380)
  implicitHeight: Math.max(1, Math.ceil(col.implicitHeight))
  visible: shown.count > 0 && !Notifs.historyOpen
  color: "transparent"
  exclusionMode: ExclusionMode.Normal  // sit below the bar
  WlrLayershell.namespace: "monoline-toasts"
  WlrLayershell.layer: WlrLayer.Overlay

  ListModel { id: shown }

  property var hooked: ({})  // notification id -> closed already connected
  function remove(n): void {
    for (let i = 0; i < shown.count; i++)
      if (shown.get(i).n === n) { shown.remove(i); return; }
  }
  // Test hook: act on the newest toast as if its [key] was clicked.
  function invoke(key: string): bool { return shown.count > 0 && rep.itemAt(0)?.invoke(key); }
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

  Column {
    id: col
    width: parent.width
    spacing: Theme.px(8)
    Repeater {
      id: rep
      model: shown
      delegate: NotifCard {
        id: toast
        required property var model
        n: model.n
        width: col.width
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
}
