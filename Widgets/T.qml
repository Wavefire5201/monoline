import QtQuick
import qs.Theme

// Monospace text in the current switcher font.
Text {
  color: Theme.fg
  font.family: Theme.font
  font.pixelSize: Theme.size
  renderType: Text.NativeRendering
  verticalAlignment: Text.AlignVCenter
}
