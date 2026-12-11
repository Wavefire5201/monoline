pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.Theme
import qs.Services
import qs.Widgets

// One pinned image on its screen's PinLayer. A region pin opens exactly over what it shows; a file
// pin opens centred, at most 70% of the screen. Drag moves it, scroll zooms around the pointer,
// ^scroll fades it; double-click, middle-click or Esc closes it. Click it first for the keys:
// c copies, s saves to Screenshots, e edits in satty, 0 resets the zoom.
Item {
  id: frame
  required property var host
  required property int pid
  required property string file
  required property string screen
  required property real x0
  required property real y0
  required property real w0
  required property real h0
  readonly property bool here: frame.screen === frame.host.screen.name
  readonly property Region region: Region { item: frame }
  // The screen's size: the window's own reads 100×100, then 0, until it is mapped.
  readonly property real sw: frame.host.screen.width
  readonly property real sh: frame.host.screen.height

  visible: frame.here && img.status === Image.Ready
  // The image's size at zoom 1, in logical pixels.
  readonly property real fit: frame.w0 > 0 ? 1 : Math.min(1, 0.7 * frame.sw / Math.max(1, img.implicitWidth), 0.7 * frame.sh / Math.max(1, img.implicitHeight))
  readonly property real baseW: (frame.w0 > 0 ? frame.w0 : img.implicitWidth) * frame.fit
  readonly property real baseH: (frame.h0 > 0 ? frame.h0 : img.implicitHeight) * frame.fit
  property real zoom: 1
  // One pixel of border round the image: a region pin's image sits exactly on what it shows.
  x: frame.x0 - 1
  y: frame.y0 - 1
  width: Math.round(frame.baseW * frame.zoom) + 2
  height: Math.round(frame.baseH * frame.zoom) + 2

  Component.onCompleted: if (frame.here) frame.host.frames = frame.host.frames.concat([frame])
  Component.onDestruction: frame.host.frames = frame.host.frames.filter(f => f !== frame)

  function clampPos(): void {
    frame.x = Math.max(-frame.width + 40, Math.min(frame.sw - 40, frame.x));
    frame.y = Math.max(-frame.height + 40, Math.min(frame.sh - 40, frame.y));
  }
  // A file pin is centred once its image has loaded (its size known).
  property bool placed: frame.x0 >= 0
  function place(): void {
    if (frame.placed || img.status !== Image.Ready) return;
    frame.x = Math.round((frame.sw - frame.width) / 2);
    frame.y = Math.round((frame.sh - frame.height) / 2);
    frame.placed = true;
  }
  function run(cmd: string): void { Quickshell.execDetached(["sh", "-c", cmd, "sh", frame.file, Tools.pictures]); }

  Rectangle {
    anchors.fill: parent
    color: Theme.bg
    border { width: 1; color: mouse.containsMouse || frame.activeFocus ? Theme.green : Theme.line2 }
    Behavior on border.color { ColorAnimation { duration: Theme.anim } }
  }
  Image {
    id: img
    x: 1
    y: 1
    width: parent.width - 2
    height: parent.height - 2
    source: "file://" + frame.file
    fillMode: Image.Stretch
    smooth: frame.zoom !== 1 || frame.fit !== 1
    mipmap: frame.zoom < 1 || frame.fit < 1
    cache: false
    onStatusChanged: frame.place()
  }

  // What it does, while the pointer is over it and there is room.
  Rectangle {
    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
    height: hint.implicitHeight + Theme.px(8)
    color: Theme.bg
    opacity: mouse.containsMouse && !mouse.pressed && frame.width > Theme.px(260) ? 0.9 : 0
    Behavior on opacity { NumberAnimation { duration: Theme.anim } }
    T {
      id: hint
      anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: Theme.px(8); rightMargin: Theme.px(8) }
      text: `drag · scroll zoom ${Math.round(frame.zoom * 100)}% · ^scroll fade · dbl-click close · click, then c copy  s save  e edit`
      color: Theme.dim
      font.pixelSize: Math.max(10, Theme.size - 3)
      elide: Text.ElideRight
    }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
    preventStealing: true
    property real dx: 0
    property real dy: 0
    onPressed: e => { dx = e.x; dy = e.y; frame.forceActiveFocus(); }
    // Positions are the frame's own, and it moves with them: the offset from the press is the move.
    onPositionChanged: e => { if (pressed) { frame.x += e.x - dx; frame.y += e.y - dy; frame.clampPos(); } }
    onClicked: e => { if (e.button === Qt.MiddleButton) Pins.close(frame.pid); }
    onDoubleClicked: e => { if (e.button === Qt.LeftButton) Pins.close(frame.pid); }
    onWheel: w => {
      if (w.modifiers & Qt.ControlModifier) { img.opacity = Math.max(0.2, Math.min(1, img.opacity + (w.angleDelta.y > 0 ? 0.1 : -0.1))); return; }
      const z = Math.max(0.2, Math.min(4, frame.zoom * (w.angleDelta.y > 0 ? 1.1 : 1 / 1.1)));
      // Keep the point under the pointer where it is.
      const f = z / frame.zoom;
      frame.x += w.x * (1 - f);
      frame.y += w.y * (1 - f);
      frame.zoom = z;
      frame.clampPos();
    }
  }

  Keys.onPressed: e => {
    if (e.key === Qt.Key_Escape || e.key === Qt.Key_Q) Pins.close(frame.pid);
    else if (e.key === Qt.Key_C) frame.run('wl-copy --type image/png < "$1"');
    else if (e.key === Qt.Key_S) frame.run('mkdir -p "$2/Screenshots" && cp "$1" "$2/Screenshots/pin-$(date +%Y-%m-%d_%H-%M-%S).png"');
    else if (e.key === Qt.Key_E && Tools.has("satty")) frame.run('satty -f "$1"');
    else if (e.key === Qt.Key_0) frame.zoom = 1;
    else return;
    e.accepted = true;
  }
}
