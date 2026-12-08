pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Default sink/source volume and mute.
Singleton {
  id: root

  readonly property PwNode sink: Pipewire.defaultAudioSink
  readonly property PwNode source: Pipewire.defaultAudioSource
  readonly property bool ready: !!sink?.ready && !!sink.audio  // bound, not just present
  readonly property real volume: sink?.audio?.volume ?? 0
  readonly property bool muted: sink?.audio?.muted ?? false
  readonly property bool micMuted: source?.audio?.muted ?? false

  function setVolume(v: real): void { if (root.ready) root.sink.audio.volume = Math.max(0, Math.min(1, v)); }
  function step(steps: int): void { root.setVolume(Math.round((root.volume + steps * 0.05) * 20) / 20); }
  function toggleMute(): void { if (root.ready) root.sink.audio.muted = !root.sink.audio.muted; }
  function toggleMicMute(): void { if (root.source?.audio) root.source.audio.muted = !root.source.audio.muted; }

  PwObjectTracker { objects: [root.sink, root.source] }
}
