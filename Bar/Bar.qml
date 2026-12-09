import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Theme
import qs.Services
import qs.Widgets

// Full-width bottom bar: three groups of segments (barLeft, barCenter, barRight in settings), 1px
// hairline on top. Only listed segments are created, so a hidden one costs nothing.
PanelWindow {
  id: bar

  required property var modelData
  screen: modelData
  // This screen's Hyprland monitor: workspaces and the title follow it when there are several.
  readonly property var monitor: Hyprland.monitorFor(modelData)

  anchors { bottom: true; left: true; right: true }
  implicitHeight: Theme.barHeight + 1
  // Slightly see-through; the hairline and the text stay solid. barOpacity in settings.json.
  color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, Math.max(0.3, Math.min(1, Settings.barOpacity)))
  WlrLayershell.namespace: "monoline-bar"
  WlrLayershell.layer: WlrLayer.Top

  // Loaded segments by name (absent when not in any list).
  property var segs: ({})
  readonly property var title: segs.title ?? null
  readonly property var tray: segs.tray ?? null
  readonly property var clock: segs.clock ?? null
  readonly property var sys: segs.sys ?? null
  readonly property var vol: segs.volume ?? null
  readonly property alias rightGroup: right
  readonly property alias centerGroup: center
  readonly property var segments: ({ media: !!segs.media?.visible, tray: !!segs.tray?.visible, privacy: !!segs.privacy?.visible,
                                      ai: !!segs.ai?.visible, notif: !!segs.notif?.visible, bt: !!segs.bt?.visible,
                                      coffee: !!segs.coffee?.visible, battery: !!segs.battery?.visible, network: !!segs.network?.visible,
                                      workspaces: !!segs.workspaces?.visible, title: !!segs.title?.visible, clock: !!segs.clock?.visible,
                                      volume: !!segs.volume?.visible, sys: !!segs.sys?.visible })
  signal openHistory()
  signal openCommands(string query)

  function register(name: string, item: var): void { const s = Object.assign({}, bar.segs); if (item) s[name] = item; else delete s[name]; bar.segs = s; }

  IdleInhibitor { window: bar; enabled: Settings.coffee }

  Component { id: cWorkspaces; Workspaces { monitor: bar.monitor } }
  Component { id: cMedia; MediaSeg {} }
  Component { id: cTitle; Title { monitor: bar.monitor; maxWidth: Math.min(700, Math.max(0, right.x - left.width - 48 - center.othersWidth)) } }
  Component { id: cTray; Tray { barWindow: bar } }
  Component { id: cPrivacy; PrivacySeg {} }
  Component { id: cAi; AiSeg {} }
  Component { id: cSys; SysSeg { barWindow: bar } }
  Component { id: cNetwork; NetworkSeg {} }
  Component { id: cBattery; BatterySeg {} }
  Component { id: cBt; BtSeg { onOpenCommands: bar.openCommands("bluetooth") } }
  Component { id: cVolume; Volume {} }
  Component { id: cCoffee; Coffee {} }
  Component { id: cNotif; NotifSeg { onOpenHistory: bar.openHistory() } }
  Component { id: cClock; Clock { barWindow: bar } }
  readonly property var comps: ({ workspaces: cWorkspaces, media: cMedia, title: cTitle, tray: cTray, privacy: cPrivacy, ai: cAi,
                                   sys: cSys, network: cNetwork, battery: cBattery, bt: cBt, volume: cVolume, coffee: cCoffee,
                                   notif: cNotif, clock: cClock })

  // Top hairline, under the content so the tray sweep can light it.
  Rectangle {
    width: parent.width
    height: 1
    color: Theme.line
  }

  Item {
    id: content
    y: 1
    width: parent.width
    height: Theme.barHeight

    Group { id: left; bar: bar; names: Settings.barLeft; side: "left" }

    // Centred on the bar, but never over the side groups.
    Group {
      id: center
      bar: bar
      names: Settings.barCenter
      side: "center"
      readonly property real othersWidth: implicitWidth - (bar.segs.title?.visible && center.names.includes("title") ? bar.segs.title.implicitWidth : 0)
      x: Math.max(left.width + 24, Math.min((content.width - implicitWidth) / 2, right.x - 24 - implicitWidth))
    }

    Group { id: right; bar: bar; names: Settings.barRight; anchors.right: parent.right }
  }
}
