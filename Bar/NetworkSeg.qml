import QtQuick
import Quickshell.Networking
import qs.Theme
import qs.Widgets
import "../Helpers/Fmt.js" as Fmt

// Wi-Fi name and signal ("wifi home 72%"), or a red "offline" when NetworkManager reports no
// connectivity. Hidden on a wired connection, and without NetworkManager.
Seg {
  id: seg
  readonly property var devices: Networking.devices.values
  readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi && d.connected) ?? null
  readonly property var net: wifi ? (wifi.networks?.values ?? []).find(n => n.connected) ?? null : null
  // NetworkManager's own verdict: Quickshell lists only Wi-Fi devices, so a wired link can't be seen here.
  readonly property bool offline: Networking.connectivity === NetworkConnectivity.None
  visible: !!wifi || offline

  T { visible: seg.offline; text: "offline"; color: Theme.red }
  T { visible: !!seg.wifi; text: "wifi "; color: Theme.dim }
  T { visible: !!seg.net; text: Fmt.elide(seg.net?.name ?? "", 20) }
  T { visible: !!seg.net; text: " " + Math.round((seg.net?.signalStrength ?? 0) * 100) + "%"; color: Theme.dim }
}
