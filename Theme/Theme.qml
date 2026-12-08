pragma Singleton
import QtQuick
import Quickshell
import qs.Services

// Everforest dark, hairline metrics. Everything visual reads from here.
Singleton {
  readonly property color bg: "#1e2326"
  readonly property color bgAlpha: "#f51e2326"
  readonly property color fg: "#d3c6aa"
  readonly property color dim: "#7a8478"
  readonly property color faint: "#4f585e"
  readonly property color line: "#414b50"
  readonly property color line2: "#374145"
  readonly property color sel: "#2e383c"
  readonly property color green: "#a7c080"
  readonly property color aqua: "#7fbbb3"
  readonly property color red: "#e67e80"
  readonly property color yellow: "#dbbc7f"
  readonly property color purple: "#d699b6"
  readonly property color orange: "#e69875"

  readonly property string font: Fonts.family(Settings.font)
  readonly property int size: 13
  readonly property int small: 12
  readonly property int barHeight: 28
  readonly property int pad: 10
  readonly property int anim: 140
}
