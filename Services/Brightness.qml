pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Screen brightness: a laptop backlight through brightnessctl, or else external monitors over DDC/CI
// through ddcutil (no root: the i2c devices are the logged-in user's). `available` once one answers.
// Every display moves together; `level` is the focused screen's (0–1). Writes are coalesced: the
// level changes at once and the newest value goes out when the last write is done, since a DDC write
// takes about a quarter of a second. step() and set() fire stepped() for the OSD; the bar's own
// changes don't, the segment shows them.
Singleton {
  id: root
  property string backend: ""  // "backlight", "ddc" or "" (none found)
  readonly property bool available: backend !== ""
  // [{bus, connector ("DP-1"), max, value}]; one entry, bus -1, for a backlight (value in percent).
  property var displays: []
  readonly property var focused: displays.find(d => d.connector === Wm.focusedScreen?.name) ?? displays[0] ?? null
  readonly property real level: focused ? focused.value / focused.max : 0
  signal stepped()

  // Percent of the range up (+) or down (-), or to a percent of it.
  function step(pct: int): void { if (root.move(pct, true)) root.stepped(); }
  function set(pct: int): void { if (root.move(pct, false)) root.stepped(); }
  function barStep(pct: int): void { root.move(pct, true); }

  function move(pct: int, relative: bool): bool {
    if (!root.available || (relative && pct === 0)) return false;
    // A backlight at 0 is a black panel; a monitor at 0 is only dim.
    const low = root.backend === "backlight" ? 1 : 0;
    root.displays = root.displays.map(d => {
      const v = relative ? Math.round(d.value / d.max * 100) + pct : pct;
      return Object.assign({}, d, { value: Math.round(Math.max(low, Math.min(100, v)) * d.max / 100) });
    });
    root.flush();
    return true;
  }

  // Writes the current values when the last write is done; finishing writes again if they moved since.
  property var written: ({})
  function flush(): void {
    if (writer.running) return;
    const todo = root.displays.filter(d => root.written[d.bus] !== d.value);
    if (!todo.length) return;
    const w = Object.assign({}, root.written);
    for (const d of todo) w[d.bus] = d.value;
    root.written = w;
    writer.command = root.backend === "backlight"
      ? ["brightnessctl", "-q", "-c", "backlight", "set", todo[0].value + "%"]
      : ["sh", "-c", todo.map(d => `ddcutil --bus ${d.bus} setvcp 10 ${d.value} --noverify`).join("; ")];
    writer.running = true;
  }
  Process { id: writer; onExited: root.flush() }

  // Reads the hardware again (the monitor's own buttons, a new screen). Not while a write is out.
  function refresh(): void { if (!probe.running && !writer.running) probe.running = true; }

  Process {
    id: probe
    running: true
    // A backlight first; else each DDC display's bus and connector, then its brightness.
    command: ["sh", "-c", `
      if brightnessctl -m -c backlight info 2>/dev/null; then exit; fi
      command -v ddcutil >/dev/null || exit
      echo @ddc
      ddcutil detect --brief 2>/dev/null | awk '/^[^ ]/{b=""} /I2C bus:/{sub(".*i2c-","",$0); b=$0}
        /DRM connector:/ && b!=""{sub(/.*card[0-9]+-/,"",$0); print b, $0}' | while read -r bus conn; do
        echo "$bus $conn $(ddcutil --bus "$bus" getvcp 10 --brief 2>/dev/null)"
      done`]
    stdout: StdioCollector { onStreamFinished: root.parse(text) }
  }
  function parse(text: string): void {
    const lines = text.trim().split("\n").filter(Boolean);
    let found = [], backend = "";
    if (lines[0] === "@ddc") {
      // "11 DP-1 VCP 10 C 40 100"
      for (const l of lines.slice(1)) {
        const m = l.match(/^(\d+) (\S+) VCP 10 C (\d+) (\d+)$/);
        if (m && +m[4] > 0) found.push({ bus: +m[1], connector: m[2], value: +m[3], max: +m[4] });
      }
      if (found.length) backend = "ddc";
    } else {
      // brightnessctl -m: "name,class,raw,percent%,max"
      const m = lines.pop()?.split(",") ?? [];
      if (m.length >= 4 && m[3].endsWith("%")) { found = [{ bus: -1, connector: "", value: parseInt(m[3]), max: 100 }]; backend = "backlight"; }
    }
    const w = {};
    for (const d of found) w[d.bus] = d.value;
    root.written = w;
    root.displays = found;
    root.backend = backend;
  }

  // A monitor plugged in or out: look again once it has settled.
  Timer { id: replug; interval: 2000; onTriggered: root.refresh() }
  Connections { target: Quickshell; function onScreensChanged() { replug.restart(); } }
}
