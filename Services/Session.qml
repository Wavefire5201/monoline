pragma Singleton
import QtQuick
import Quickshell

// Locking. With lockScreen set, lock() shows monoline's own lock (Lock/Lock.qml); otherwise it runs
// hyprlock or `loginctl lock-session`, after the launcher has had time to close.
Singleton {
  id: root

  property bool locked: false

  function lock(): void {
    if (Settings.lockScreen) root.locked = true;
    else Quickshell.execDetached(["sh", "-c", "sleep 0.2; " + (Tools.has("hyprlock") ? "pidof hyprlock || hyprlock" : "loginctl lock-session")]);
  }
}
