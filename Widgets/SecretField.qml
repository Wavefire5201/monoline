import QtQuick
import qs.Theme

// A password box. It draws dots for the typed text and never shows it; the owner keeps the text,
// so it can clear it after each try.
Rectangle {
  id: root
  property string text: ""
  property bool busy: false
  property bool failed: false
  property string placeholder: "password"
  signal edited(string value)
  signal accepted()
  signal escaped()

  implicitWidth: Theme.px(260)
  implicitHeight: Theme.px(32)
  color: "transparent"
  border.width: 1
  border.color: root.failed ? Theme.red : input.activeFocus ? Theme.line : Theme.line2

  T {
    anchors.centerIn: parent
    text: root.busy ? "checking…" : root.text ? "•".repeat(Math.min(root.text.length, 24)) : root.placeholder
    color: root.text && !root.busy ? Theme.fg : Theme.faint
  }
  TextInput {
    id: input
    anchors.fill: parent
    opacity: 0
    focus: true
    echoMode: TextInput.Password
    enabled: !root.busy
    text: root.text
    onTextEdited: root.edited(text)
    onAccepted: if (root.text) root.accepted()
    Keys.onEscapePressed: root.escaped()
  }
}
