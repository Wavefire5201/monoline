import QtQuick
import qs.Theme

// A launcher item's icon: theme icon path, else a glyph (emoji, ⏸, ⎘), else a dim dot.
Item {
  id: root
  property string icon: ""
  property string glyph: ""
  property color glyphColor: Theme.green
  property int size: Theme.px(16)
  // A light square behind the image: favicons are often dark marks made for white tabs.
  property bool plate: false
  implicitWidth: size
  implicitHeight: size

  // Decode at display size and don't keep it after the row goes: theme icons (often 256-512 px) were
  // decoded full size and cached, ~45 MB after a few searches.
  Rectangle {
    anchors.fill: parent
    visible: root.plate && img.visible && img.status === Image.Ready
    color: Theme.fg
  }
  Image {
    id: img
    anchors { fill: parent; margins: root.plate ? Math.max(1, Math.round(root.size / 8)) : 0 }
    visible: root.icon !== "" && status !== Image.Error
    source: root.icon
    sourceSize { width: root.size * 2; height: root.size * 2 }
    cache: false
    asynchronous: false  // a reader thread gets its own malloc arena that never shrinks
    smooth: true
    mipmap: false
  }
  Text {
    anchors.centerIn: parent
    visible: root.icon === "" || img.status === Image.Error
    text: root.glyph || "·"
    color: root.glyph ? root.glyphColor : Theme.faint
    font { family: Theme.font; pixelSize: Math.round(root.size * 0.9) }
  }
}
