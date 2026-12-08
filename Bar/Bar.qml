import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Theme
import qs.Services
import qs.Widgets

// Full-width bottom bar: left group, centred title, right group, 1px hairline on top.
PanelWindow {
  id: bar

  required property var modelData
  screen: modelData

  anchors { bottom: true; left: true; right: true }
  implicitHeight: Theme.barHeight + 1
  // Slightly see-through; the hairline and the text stay solid. barOpacity in settings.json.
  color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, Math.max(0.3, Math.min(1, Settings.barOpacity)))
  WlrLayershell.namespace: "hairline-bar"
  WlrLayershell.layer: WlrLayer.Top

  readonly property alias title: title
  readonly property alias tray: tray
  readonly property alias clock: clock
  readonly property alias sys: sys
  readonly property alias rightGroup: right
  readonly property var segments: ({ media: media.visible, tray: tray.visible, privacy: privacy.visible,
                                      ai: ai.visible, notif: notif.visible, bt: bt.visible })
  readonly property alias vol: vol
  signal openHistory()
  signal openCommands(string query)

  IdleInhibitor { window: bar; enabled: Settings.coffee }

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

    Row {
      id: left
      height: parent.height
      Workspaces {}
      MediaSeg { id: media }
    }

    Title {
      id: title
      readonly property real room: Math.max(0, right.x - left.width - 48)
      maxWidth: Math.min(700, room)
      x: Math.max(left.width + 24, Math.min((content.width - implicitWidth) / 2, right.x - 24 - implicitWidth))
    }

    Row {
      id: right
      anchors.right: parent.right
      height: parent.height
      Tray { id: tray; barWindow: bar }
      PrivacySeg { id: privacy }
      AiSeg { id: ai }
      SysSeg { id: sys; barWindow: bar }
      BtSeg { id: bt; onOpenCommands: bar.openCommands("bluetooth") }
      Volume { id: vol }
      Coffee {}
      NotifSeg { id: notif; onOpenHistory: bar.openHistory() }
      Clock { id: clock; barWindow: bar }
    }
  }

}
