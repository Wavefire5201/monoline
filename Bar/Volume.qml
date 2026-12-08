import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets

// "vol 45%" — scroll to change, click to mute; no OSD for either (the segment shows it).
Seg {
  id: vol
  lineLeft: true
  interactive: true
  visible: Audio.ready
  readonly property string label: Audio.muted ? "vol muted" : `vol ${Math.round(Audio.volume * 100)}%`

  onClicked: Audio.barToggleMute()
  onScrolled: steps => Audio.barStep(steps)

  T { text: "vol "; color: Theme.dim }
  T { visible: !Audio.muted; text: Math.round(Audio.volume * 100) + "%" }
  T { visible: Audio.muted; text: "muted"; color: Theme.red }
}
