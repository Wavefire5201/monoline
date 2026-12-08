import QtQuick
import qs.Theme

// Monospace text in the current switcher font. Plain text: titles, clipboard rows and web page titles
// are untrusted, and "<div>" must show as written (and never fetch an <img>).
Text {
  textFormat: Text.PlainText
  color: Theme.fg
  font.family: Theme.font
  font.pixelSize: Theme.size
  renderType: Text.NativeRendering
  verticalAlignment: Text.AlignVCenter
}
