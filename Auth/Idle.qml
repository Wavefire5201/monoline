pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Services

// idleLockMinutes / idleOffMinutes. The monitors respect idle inhibitors, so coffee and a playing
// video keep the screen on. An IdleMonitor ignores a timeout change while enabled, so each timeout
// gets a fresh one.
Scope {
  Instantiator {
    model: Settings.loaded && Settings.idleLockMinutes > 0 ? [Settings.idleLockMinutes * 60] : []
    delegate: IdleMonitor {
      required property real modelData
      timeout: modelData
      onIsIdleChanged: if (isIdle) Session.lock()
    }
  }
  Instantiator {
    model: Settings.loaded && Settings.idleOffMinutes > 0 ? [Settings.idleOffMinutes * 60] : []
    delegate: IdleMonitor {
      required property real modelData
      timeout: modelData
      onIsIdleChanged: Hyprland.dispatch(`hl.dsp.dpms({ action = "${isIdle ? "disable" : "enable"}" })`)
    }
  }
}
