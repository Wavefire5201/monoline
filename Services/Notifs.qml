pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// Notification daemon. Disabled when HAIRLINE_NO_NOTIFS is set, so a dev run never takes
// org.freedesktop.Notifications from the live shell.
Singleton {
  id: root

  readonly property bool enabled: !Quickshell.env("HAIRLINE_NO_NOTIFS")
  readonly property var list: server.item?.trackedNotifications.values.slice().reverse() ?? []
  property int unread: 0
  property bool dnd: false

  signal arrived(var notification)

  function markRead(): void { root.unread = 0; }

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
        root.unread++;
        root.arrived(n);
      }
    }
  }
}
