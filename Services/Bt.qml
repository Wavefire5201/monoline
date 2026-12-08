pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth

// Default Bluetooth adapter (BlueZ). Off most of the time: the bar shows it only while it is on, and the
// launcher's "bluetooth" commands switch it and connect paired devices.
Singleton {
  id: root
  readonly property var adapter: Bluetooth.defaultAdapter
  readonly property bool present: !!adapter
  readonly property bool on: adapter?.enabled ?? false
  readonly property var paired: (adapter?.devices?.values ?? []).filter(d => d.paired)
  readonly property var connected: paired.filter(d => d.connected)

  function setOn(v: bool): void { if (root.adapter) root.adapter.enabled = v; }
  // Connecting turns the adapter on first.
  function connect(d): void {
    if (!root.on) { root.setOn(true); later.device = d; later.restart(); }
    else d.connect();
  }
  Timer { id: later; property var device: null; interval: 1500; onTriggered: device?.connect() }
}
