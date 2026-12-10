pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// The player to show: the one playing now, else the last one that played. A player that never
// played (an idle browser tab) is never shown.
Singleton {
  id: root

  readonly property var players: Mpris.players.values
  property MprisPlayer last: null
  readonly property MprisPlayer player: players.find(p => p.isPlaying) ?? (players.includes(last) ? last : null)
  readonly property bool active: !!player && !!player.trackTitle

  Instantiator {
    model: Mpris.players
    delegate: Connections {
      required property MprisPlayer modelData
      target: modelData
      function onIsPlayingChanged() { if (modelData.isPlaying) root.last = modelData; }
      Component.onCompleted: if (modelData.isPlaying) root.last = modelData
    }
  }

  // MprisPlayer.position does not tick on its own.
  Timer {
    interval: 1000
    repeat: true
    running: root.player?.isPlaying ?? false
    onTriggered: root.player.positionChanged()
  }
}
