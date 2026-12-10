pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// Notification daemon. Disabled when MONOLINE_NO_NOTIFS is set, so a dev run never takes
// org.freedesktop.Notifications from the live shell.
Singleton {
  id: root

  readonly property bool enabled: !Quickshell.env("MONOLINE_NO_NOTIFS")
  readonly property int cap: 50
  readonly property int defaultTimeout: 6000
  // Newest first.
  readonly property var list: server.item?.trackedNotifications.values.slice().reverse() ?? []
  property int unread: 0
  property bool dnd: false
  property bool historyOpen: false
  property var arrivedAt: ({})

  signal arrived(Notification notification)

  function markRead(): void { root.unread = 0; }
  function clear(): void { root.list.slice().forEach(n => n.dismiss()); root.unread = 0; }
  function time(n): string {
    const d = n ? root.arrivedAt[n.id] : null;
    return d ? Qt.formatTime(d, "hh:mm") : "";
  }
  // image://icon/<name or path> draws a checkerboard when missing; resolve it so a missing icon shows nothing.
  function imageSource(n): string {
    const src = n?.image || (n?.appIcon ? "image://icon/" + n.appIcon : "");
    if (!src.startsWith("image://icon/")) return src;
    const name = src.slice("image://icon/".length);
    if (name.startsWith("/")) return "file://" + name;
    if (name.startsWith("file://")) return name;
    return Quickshell.iconPath(name, true);
  }
  function critical(n): bool { return n?.urgency === NotificationUrgency.Critical; }
  // ms a toast stays up; 0 = until dismissed. expireTimeout arrives in ms (notify-send -t 1000 → 1000).
  function timeout(n): int {
    if (root.critical(n)) return 0;
    return n?.expireTimeout > 0 ? Math.round(n.expireTimeout) : root.defaultTimeout;
  }

  LazyLoader {
    id: server
    active: root.enabled
    NotificationServer {
      keepOnReload: false
      actionsSupported: true
      bodyMarkupSupported: true
      bodyHyperlinksSupported: true
      imageSupported: true
      persistenceSupported: true
      onNotification: n => {
        n.tracked = true;
        root.arrivedAt[n.id] = new Date();
        root.unread++;
        // n is not in trackedNotifications yet here, oldest first.
        const older = trackedNotifications.values.filter(x => x !== n);
        older.slice(0, Math.max(0, older.length + 1 - root.cap)).forEach(x => x.dismiss());
        root.arrived(n);
      }
    }
  }

  // A replacement (replaces_id, notify-send -r) updates the existing object in place and emits no new
  // `notification`, so watch each one: new text counts as a new arrival (toast again, unread, time).
  Instantiator {
    model: server.item?.trackedNotifications ?? null
    delegate: Scope {
      id: watch
      required property Notification modelData
      Connections {
        target: watch.modelData
        function onSummaryChanged() { again.restart(); }
        function onBodyChanged() { again.restart(); }
      }
      Timer {  // summary and body change together: one arrival
        id: again
        interval: 0
        onTriggered: {
          root.arrivedAt[watch.modelData.id] = new Date();
          root.unread++;
          root.arrived(watch.modelData);
        }
      }
    }
  }
}
