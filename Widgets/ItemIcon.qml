import QtQuick
import qs.Theme

// A launcher item's icon: theme icon path, else a glyph (emoji, ⏸, ⎘), else a dim dot.
Item {
  id: root
  property string icon: ""
  property string glyph: ""
  property color glyphColor: Theme.green
  property int size: Theme.px(16)
  implicitWidth: size
  implicitHeight: size

  // Decode at display size and don't keep it after the row goes: theme icons (often 256-512 px) were
  // decoded full size and cached, ~45 MB after a few searches.
  Image {
    anchors.fill: parent
    visible: root.icon !== ""
    source: root.icon
    sourceSize { width: root.size * 2; height: root.size * 2 }
    cache: false
    asynchronous: false  // a reader thread gets its own malloc arena that never shrinks
    smooth: true
    mipmap: false
  }
  Text {
    anchors.centerIn: parent
    visible: root.icon === ""
    text: root.glyph || "·"
    color: root.glyph ? root.glyphColor : Theme.faint
    font { family: Theme.font; pixelSize: Math.round(root.size * 0.9) }
  }
}
