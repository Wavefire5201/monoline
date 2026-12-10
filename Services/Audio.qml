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

  // Written with wpctl: noctalia-qs 0.0.12 drops writes to a Bluetooth sink's volume.
  function setVolume(v: real): void {
    if (!root.ready) return;
    root.pending = Math.max(0, Math.min(1, v));
    pendingEnd.restart();
    Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", root.pending.toFixed(2)]);
  }
  // Steps build on the last volume asked for until the sink reports it, so a fast scroll loses none.
  function step(steps: int): void {
    const base = root.pending >= 0 ? root.pending : root.volume;
    root.setVolume(Math.round((base + steps * 0.05) * 20) / 20);
  }
  function toggleMute(): void { if (root.ready) Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]); }
  property real pending: -1
  Timer { id: pendingEnd; interval: 500; onTriggered: root.pending = -1 }

  // Changes made on the bar itself: the bar's meter already shows them, so the OSD stays down.
  property real quietUntil: 0
  function barStep(steps: int): void { root.quietUntil = Date.now() + 400; root.step(steps); }
  function barToggleMute(): void { root.quietUntil = Date.now() + 400; root.toggleMute(); }

  PwObjectTracker { objects: [root.sink, root.source] }
}
