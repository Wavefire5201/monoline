pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Theme
import qs.Services
import qs.Widgets
import "../Helpers/Fmt.js" as Fmt

// "vol ████████████░░░░░░░░ 62%" in a green hairline box, bottom centre of the focused screen;
// "bri …" in yellow after a brightness step.
// Shows on changes to the default sink's volume/mute or the default source's mute, from any source
// (keys, pavucontrol, wpctl). Values seen while a default node is (re)bound don't count, so startup
// and device switches stay quiet.
PanelWindow {
  id: root
  property string kind: "vol"
  readonly property bool shown: visible
  readonly property real value: kind === "bri" ? Brightness.level : Audio.volume
  readonly property bool muted: kind === "mic" ? Audio.micMuted : kind === "vol" && Audio.muted
  readonly property string text: kind === "mic"
      ? "mic " + (Audio.micMuted ? "muted" : "on")
      : muted ? "vol muted"
      : `${kind} ${meter.on}${meter.off} ${Math.round(value * 100)}%`
  readonly property var meter: Fmt.meter(value, 20)

  screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
  anchors.bottom: true
  margins.bottom: 120
  implicitWidth: box.implicitWidth
  implicitHeight: box.implicitHeight
  visible: false
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "monoline-osd"
  WlrLayershell.layer: WlrLayer.Overlay
  mask: Region {}  // never takes input

  function show(kind: string): void {
    if (kind !== "bri" && Date.now() < Audio.quietUntil) return;  // changed on the bar
    root.kind = kind;
    root.visible = true;
    hide.restart();
  }

  Timer { id: hide; interval: 1200; onTriggered: root.visible = false }

  // Arm only once the default nodes have settled, and re-arm after a device switch.
  property bool armed: false
  Timer { id: arm; interval: 500; onTriggered: root.armed = Audio.ready }
  Connections {
    target: Audio
    function onSinkChanged() { root.armed = false; arm.restart(); }
    function onSourceChanged() { root.armed = false; arm.restart(); }
    function onReadyChanged() { root.armed = false; arm.restart(); }
    function onVolumeChanged() { if (root.armed) root.show("vol"); }
    function onMutedChanged() { if (root.armed) root.show("vol"); }
    function onMicMutedChanged() { if (root.armed) root.show("mic"); }
  }
  Connections { target: Brightness; function onStepped() { root.show("bri"); } }
  Component.onCompleted: arm.start()

  Rectangle {
    id: box
    // Whole pixels: the window rounds a fractional width down and cut off the right border.
    implicitWidth: Math.ceil(row.implicitWidth) + 28
    implicitHeight: Math.ceil(row.implicitHeight) + 16
    color: Theme.bg
    border { width: 1; color: root.muted ? Theme.red : root.kind === "bri" ? Theme.yellow : Theme.green }

    Row {
      id: row
      anchors.centerIn: parent
      T { text: root.kind; color: Theme.dim }
      T {
        visible: root.kind !== "mic" && !root.muted
        text: " " + root.meter.on; color: root.kind === "bri" ? Theme.yellow : Theme.green
      }
      T {
        visible: root.kind !== "mic" && !root.muted
        text: root.meter.off; color: Theme.faint
      }
      T {
        text: root.kind === "mic" ? (Audio.micMuted ? " muted" : " on")
            : root.muted ? " muted" : ` ${Math.round(root.value * 100)}%`
        color: root.muted ? Theme.red : Theme.fg
      }
    }
  }
}
