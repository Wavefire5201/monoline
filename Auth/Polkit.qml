pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Polkit
import Quickshell.Wayland
import qs.Theme
import qs.Widgets

// The polkit agent (polkitAgent in settings): answers the password prompts of pkexec, systemctl,
// disk mounts and the like. Polkit takes one agent per session, so it stays unregistered while
// another (polkit-kde, polkit-gnome) runs. The dialog exists only while a request is open.
Scope {
  id: root

  // A stand-in request from the debug IPC, for tests; otherwise the agent's.
  property var fake: null
  readonly property var flow: root.fake ?? agent.flow
  readonly property bool registered: agent.isRegistered
  readonly property var dialog: loader.item

  PolkitAgent { id: agent }

  LazyLoader {
    id: loader
    active: !!root.flow && !root.flow.isCompleted

    PanelWindow {
      id: win
      property string typed: ""
      readonly property bool busy: !(root.flow?.isResponseRequired ?? false)

      function submit(): void {
        root.flow.submit(win.typed);
        win.typed = "";
      }
      function cancel(): void { root.flow.cancelAuthenticationRequest(); }

      screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
      anchors.top: true
      margins.top: Math.round((screen?.height ?? 1440) * 0.2) // qmllint disable redundant-optional-chaining
      implicitWidth: box.implicitWidth
      implicitHeight: box.implicitHeight
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "monoline-polkit"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      Rectangle {
        id: box
        implicitWidth: Theme.px(460)
        implicitHeight: col.implicitHeight + 2 * Theme.pad
        color: Theme.bg
        border.width: 1
        border.color: Theme.line

        Column {
          id: col
          x: Theme.pad
          y: Theme.pad
          width: parent.width - 2 * Theme.pad
          spacing: Theme.px(8)

          T { text: "authenticate"; color: Theme.dim }
          T {
            width: parent.width
            text: root.flow?.message ?? ""
            wrapMode: Text.Wrap
          }
          SecretField {
            width: parent.width
            text: win.typed
            busy: win.busy
            failed: root.flow?.failed ?? false
            placeholder: (root.flow?.inputPrompt ?? "").replace(/:\s*$/, "").toLowerCase() || "password"
            onEdited: value => win.typed = value
            onAccepted: win.submit()
            onEscaped: win.cancel()
          }
          T {
            width: parent.width
            text: root.flow?.supplementaryMessage || (root.flow?.failed ? "wrong password" : "↵ authenticate · esc cancel")
            color: root.flow?.supplementaryIsError || root.flow?.failed ? Theme.red : Theme.faint
            font.pixelSize: Theme.small
            wrapMode: Text.Wrap
          }
        }
      }
    }
  }
}
