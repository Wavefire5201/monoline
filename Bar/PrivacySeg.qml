import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets

// "● mic vesktop" — red while any app uses the mic, camera or screen capture.
Seg {
  id: seg
  lineLeft: true
  visible: Privacy.any
  readonly property var parts: [
    ["mic", Privacy.mic], ["cam", Privacy.cam], ["scr", Privacy.screen]
  ].filter(p => p[1].length).map(p => p[0] + " " + p[1].join(","))

  T { text: "● " + seg.parts.join("  "); color: Theme.red }
}
