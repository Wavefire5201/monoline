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

  readonly property string font: Fonts.family
  // Every metric scales with the text size: layout numbers are written at the 13 px design size and
  // go through px(). fontSize in settings, 15 px by default (reads at arm's length on a 32" 1440p screen).
  readonly property int size: Settings.fontSize
  readonly property int small: size - 2
  function px(n: real): int { return Math.round(n * size / 13); }
  readonly property int barHeight: px(28)
  readonly property int pad: px(10)
  readonly property int anim: 140
}
