import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets

// "♪ nujabes – aruarian dance 2:41/4:07" — click play/pause, middle-click next, scroll prev/next.
Seg {
  id: seg
  lineRight: true
  interactive: true
  visible: Media.active
  readonly property var p: Media.player
  readonly property bool playing: p?.isPlaying ?? false

  function mmss(s: real): string {
    const t = Math.max(0, Math.floor(s));
    return Math.floor(t / 60) + ":" + String(t % 60).padStart(2, "0");
  }

  onClicked: e => e.button === Qt.MiddleButton ? p?.next() : p?.togglePlaying()
  onScrolled: steps => steps > 0 ? p?.previous() : p?.next()

  T { text: seg.playing ? "♪ " : "‖ "; color: seg.playing ? Theme.green : Theme.dim }
  T {
    text: [seg.p?.trackArtist, seg.p?.trackTitle].filter(Boolean).join(" – ").toLowerCase()
    width: Math.min(implicitWidth, 340)
    elide: Text.ElideRight
    color: seg.playing ? Theme.fg : Theme.dim
  }
  T {
    visible: !!seg.p?.lengthSupported && seg.p.length > 0
    text: "  " + seg.mmss(seg.p?.position ?? 0) + "/" + seg.mmss(seg.p?.length ?? 0)
    color: Theme.dim
  }
}
