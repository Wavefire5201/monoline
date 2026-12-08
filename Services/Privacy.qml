pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Apps using the mic, camera or screen capture. Stream logic ported from noctalia's privacy-indicator (MIT).
Singleton {
  id: root

  property var mic: []
  property var cam: []
  property var screen: []
  readonly property bool any: mic.length + cam.length + screen.length > 0

  function appName(node): string { return node.properties["application.name"] || node.nickname || node.name || ""; }
  function linked(node, links): bool { return links.some(l => l && (l.source === node || l.target === node)); }
  function uniq(list): var { return [...new Set(list.filter(Boolean))]; }

  function isScreenShare(node): bool {
    const cls = node.properties["media.class"] || "";
    if (cls.includes("Audio") || !cls.includes("Video")) return false;
    const name = (node.properties["media.name"] || "").toLowerCase();
    return /^(xdph-streaming|gsr-default|game capture|screen|desktop|display|cast|webrtc|v4l2)/.test(name)
        || /screen-cast|screen-capture|desktop-capture|monitor-capture|window-capture|game-capture/.test(name);
  }

  function update(): void {
    if (!Pipewire.ready) return;
    const nodes = Pipewire.nodes.values.filter(n => n?.properties);
    const links = Pipewire.links.values;
    root.mic = root.uniq(nodes.filter(n => n.isStream && n.audio && !n.isSink
        && n.properties["media.class"] === "Stream/Input/Audio"
        && n.properties["stream.capture.sink"] !== "true"
        && root.linked(n, links)).map(root.appName));
    root.screen = root.uniq(nodes.filter(n => root.isScreenShare(n) && root.linked(n, links)).map(root.appName));
  }

  PwObjectTracker { objects: Pipewire.ready ? Pipewire.nodes.values : [] }
  Connections { target: Pipewire.nodes; function onValuesChanged() { debounce.restart(); } }
  Connections { target: Pipewire.links; function onValuesChanged() { debounce.restart(); } }
  Timer { id: debounce; interval: 200; onTriggered: root.update() }

  // Camera: which processes hold a /dev/video* capture node open.
  Process {
    id: camProc
    command: ["sh", "-c", "for d in /sys/class/video4linux/video*; do [ -e \"$d/name\" ] && grep -qv Metadata \"$d/name\" && find /proc/[0-9]*/fd -lname \"/dev/$(basename \"$d\")\" 2>/dev/null; done | cut -d/ -f3 | xargs -r ps -o comm= -p | sort -u"]
    stdout: StdioCollector { onStreamFinished: root.cam = text.split("\n").filter(Boolean) }
  }
  Timer { interval: 5000; repeat: true; running: true; triggeredOnStart: true; onTriggered: { camProc.running = true; root.update(); } }
}
