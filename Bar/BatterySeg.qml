import QtQuick
import Quickshell.Services.UPower
import qs.Theme
import qs.Widgets

// "bat 87%" on a laptop, "+" while charging, red under 15%. Hidden without a laptop battery.
Seg {
  id: seg
  lineLeft: true
  readonly property var dev: UPower.displayDevice
  visible: !!dev?.ready && !!dev?.isLaptopBattery
  // UPower gives 0–1 here (some versions 0–100).
  readonly property int pct: Math.round((dev?.percentage ?? 0) > 1 ? dev.percentage : (dev?.percentage ?? 0) * 100)
  readonly property bool charging: dev?.state === UPowerDeviceState.Charging || dev?.state === UPowerDeviceState.PendingCharge
  readonly property string label: seg.visible ? `bat ${seg.pct}%${seg.charging ? "+" : ""}` : ""

  T { text: "bat "; color: Theme.dim }
  T { text: seg.pct + "%"; color: seg.pct < 15 && !seg.charging ? Theme.red : Theme.fg }
  T { visible: seg.charging; text: "+"; color: Theme.green }
}
