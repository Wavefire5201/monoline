import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets
import "../Helpers/Fmt.js" as Fmt

// "vol ██████░░░░" — scroll to change, click to mute.
Seg {
  id: vol
  lineLeft: true
  interactive: true
  visible: Audio.ready
  readonly property var m: Fmt.meter(Audio.volume, 10)

  onClicked: Audio.toggleMute()
  onScrolled: steps => Audio.step(steps)

  T { text: "vol "; color: Theme.dim }
  T { visible: !Audio.muted; text: vol.m.on; color: Theme.green }
  T { visible: !Audio.muted; text: vol.m.off; color: Theme.faint }
  T { visible: Audio.muted; text: "muted"; color: Theme.red }
}
