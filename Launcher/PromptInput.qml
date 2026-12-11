import QtQuick
import qs.Theme

// The launcher's query field in both looks; keys go to the launcher.
TextInput {
  required property var launcherModel
  required property var launcher

  text: launcherModel.query
  onTextEdited: launcherModel.query = text
  color: Theme.fg
  selectionColor: Theme.sel
  selectedTextColor: Theme.fg
  font.family: Theme.font
  renderType: Text.NativeRendering
  focus: true
  Keys.onPressed: e => launcher.handleKey(e, cursorPosition === text.length)
}
