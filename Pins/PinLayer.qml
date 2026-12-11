pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Services

// One screen's pinned images, in a transparent window over the whole screen that only takes input
// on the pins (mask). The window never moves: Hyprland animates a layer surface's moves, so a pin
// that was its own window lagged its drag, and every pointer position was off by the slide.
// Mapped only while the screen has a pin. Above the windows (WlrLayer.Top), under the launcher and OSD.
PanelWindow {
  id: pinLayer
  required property var modelData
  screen: modelData
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.namespace: "monoline-pin"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
  // This screen's frames (each registers itself).
  property var frames: []
  visible: frames.length > 0
  mask: Region { regions: pinLayer.frames.map(f => f.region) }

  Repeater {
    model: Pins.model
    PinFrame { host: pinLayer }
  }
}
