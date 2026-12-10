pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import qs.Theme
import qs.Services
import qs.Widgets

// The lock screen (lockScreen in settings): one surface per screen, a password field, PAM's `login`
// stack. The typed text lives here so every screen shows the same dots; it is cleared after each try.
Scope {
  id: root

  property string typed: ""
  property bool busy: false
  property bool failed: false
  readonly property bool secure: lock.secure

  function submit(): void {
    if (root.busy || root.typed === "") return;
    root.busy = true;
    root.failed = false;
    pam.start();
  }

  // MONOLINE_PAM_DIR points the tests at a pam_deny/pam_permit stack; honoured only in debug runs.
  PamContext {
    id: pam
    configDirectory: Quickshell.env("MONOLINE_DEBUG") === "1" && Quickshell.env("MONOLINE_PAM_DIR") ? Quickshell.env("MONOLINE_PAM_DIR") : "/etc/pam.d"
    config: "login"
    onPamMessage: if (responseRequired) respond(root.typed)
    onCompleted: result => {
      root.busy = false;
      root.typed = "";
      if (result === PamResult.Success) Session.locked = false;
      else root.failed = true;
    }
    onError: () => {
      root.busy = false;
      root.typed = "";
      root.failed = true;
    }
  }

  WlSessionLock {
    id: lock
    locked: Session.locked
    onLockedChanged: if (locked) { root.typed = ""; root.failed = false; }

    WlSessionLockSurface {
      color: Theme.bg

      SystemClock { id: clock; precision: SystemClock.Minutes }

      Column {
        anchors.centerIn: parent
        spacing: Theme.px(14)

        T {
          anchors.horizontalCenter: parent.horizontalCenter
          text: Qt.formatTime(clock.date, Settings.clock24 ? "HH:mm" : "h:mm ap").toLowerCase()
          font.pixelSize: Theme.px(56)
        }
        T {
          anchors.horizontalCenter: parent.horizontalCenter
          text: Qt.formatDate(clock.date, "dddd d MMMM").toLowerCase()
          color: Theme.dim
        }
        SecretField {
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.typed
          busy: root.busy
          failed: root.failed
          onEdited: value => { root.typed = value; root.failed = false; }
          onAccepted: root.submit()
          onEscaped: root.typed = ""
        }
        T {
          anchors.horizontalCenter: parent.horizontalCenter
          text: root.failed ? "wrong password" : " "
          color: Theme.red
          font.pixelSize: Theme.small
        }
      }
    }
  }
}
