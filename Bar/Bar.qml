import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Theme
import qs.Services
import qs.Widgets

// Full-width top bar: left group, centred title, right group, 1px hairline underneath.
PanelWindow {
  id: bar

  required property var modelData
  screen: modelData

  anchors { top: true; left: true; right: true }
  implicitHeight: Theme.barHeight + 1
  color: Theme.bg
  WlrLayershell.namespace: "hairline-bar"
  WlrLayershell.layer: WlrLayer.Top

  readonly property alias title: title
  readonly property alias rightGroup: right
  readonly property var segments: ({ media: media.visible, tray: tray.visible, privacy: privacy.visible,
                                      ai: ai.visible, notif: notif.visible })
  signal openHistory()

  IdleInhibitor { window: bar; enabled: Settings.coffee }

  Item {
    id: content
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
      SysSeg {}
      Volume {}
      Coffee {}
      NotifSeg { id: notif; onOpenHistory: bar.openHistory() }
      Clock {}
    }
  }

  Rectangle {
    anchors.bottom: parent.bottom
    width: parent.width
    height: 1
    color: Theme.line
  }
}
