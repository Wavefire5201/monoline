pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Theme
import qs.Services

// Full-width bottom bar: three groups of segments (barLeft, barCenter, barRight in settings), 1px
// hairline on top. Only listed segments are created, so a hidden one costs nothing.
PanelWindow {
  id: panel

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
  readonly property alias rightGroup: rightSide
  readonly property alias centerGroup: centerSide
  readonly property var segments: ({ media: !!segs.media?.visible, tray: !!segs.tray?.visible, privacy: !!segs.privacy?.visible,
                                      ai: !!segs.ai?.visible, notif: !!segs.notif?.visible, bt: !!segs.bt?.visible,
                                      coffee: !!segs.coffee?.visible, battery: !!segs.battery?.visible, network: !!segs.network?.visible,
                                      workspaces: !!segs.workspaces?.visible, title: !!segs.title?.visible, clock: !!segs.clock?.visible,
                                      volume: !!segs.volume?.visible, sys: !!segs.sys?.visible })
  signal openHistory()
  signal openCommands(string query)

  function register(name: string, item: var): void { const s = Object.assign({}, panel.segs); if (item) s[name] = item; else delete s[name]; panel.segs = s; }

  IdleInhibitor { window: panel; enabled: Settings.coffee }

  Component { id: cWorkspaces; Workspaces { monitor: panel.monitor } }
  Component { id: cMedia; MediaSeg {} }
  Component { id: cTitle; Title { monitor: panel.monitor; maxWidth: Math.min(700, Math.max(0, rightSide.x - leftSide.width - 48 - centerSide.othersWidth)) } }
  Component { id: cTray; Tray { barWindow: panel } }
  Component { id: cPrivacy; PrivacySeg {} }
  Component { id: cAi; AiSeg {} }
  Component { id: cSys; SysSeg { barWindow: panel } }
  Component { id: cNetwork; NetworkSeg {} }
  Component { id: cBattery; BatterySeg {} }
  Component { id: cBt; BtSeg { onOpenCommands: panel.openCommands("bluetooth") } }
  Component { id: cVolume; Volume {} }
  Component { id: cCoffee; Coffee {} }
  Component { id: cNotif; NotifSeg { onOpenHistory: panel.openHistory() } }
  Component { id: cClock; Clock { barWindow: panel } }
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

    Group { id: leftSide; bar: panel; names: Settings.barLeft; side: "left" }

    // Centred on the bar, but never over the side groups.
    Group {
      id: centerSide
      bar: panel
      names: Settings.barCenter
      side: "center"
      readonly property real othersWidth: implicitWidth - (panel.segs.title?.visible && centerSide.names.includes("title") ? panel.segs.title.implicitWidth : 0)
      x: Math.max(leftSide.width + 24, Math.min((content.width - implicitWidth) / 2, rightSide.x - 24 - implicitWidth))
    }

    Group { id: rightSide; bar: panel; names: Settings.barRight; anchors.right: parent.right }
  }
}
