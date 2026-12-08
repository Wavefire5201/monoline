import QtQuick
import qs.Theme
import qs.Widgets

// fzf look, right pane: icon + title + sub, a dashed rule, then aligned "key  value" rows.
// preview = {title, sub, rows: [[key, value]], image, text}
Item {
  id: root
  property var item: null
  readonly property var p: item?.preview ?? {}
  // Test hook: the header stays inside the pane (long URLs, page titles, qalc answers).
  function fits(): bool {
    return Math.max(head.mapToItem(root, head.paintedWidth, 0).x, sub.mapToItem(root, sub.paintedWidth, 0).x) <= root.width - 16;
  }

  Column {
    anchors { fill: parent; margins: 16 }
    spacing: 12

    Row {
      spacing: 12
      visible: !!root.item
      ItemIcon {
        anchors.verticalCenter: parent.verticalCenter
        size: 40
        icon: root.item?.icon ?? ""
        glyph: root.item?.glyph ?? ""
      }
      Column {
        anchors.verticalCenter: parent.verticalCenter
        width: root.width - 32 - 40 - 12  // pane margins, icon, spacing
        T { id: head; width: parent.width; elide: Text.ElideRight; text: root.p.title ?? root.item?.title ?? ""; font.pixelSize: Theme.size + 2 }
        T { id: sub; width: parent.width; elide: Text.ElideMiddle; text: root.p.sub ?? ""; color: Theme.dim; visible: text !== "" }
      }
    }

    // Dashed rule.
    Row {
      visible: (root.p.rows ?? []).length > 0 || !!root.p.text || !!root.p.image
      spacing: 3
      Repeater {
        model: Math.max(0, Math.floor((root.width - 32) / 7))
        Rectangle { width: 4; height: 1; color: Theme.line }
      }
    }

    Image {
      visible: status === Image.Ready
      source: root.p.image ?? ""
      width: Math.min(sourceSize.width, root.width - 32)
      height: Math.min(sourceSize.height, 200)
      sourceSize.width: 480  // decode near display size (OG images are often 1200 px+)
      fillMode: Image.PreserveAspectFit
      horizontalAlignment: Image.AlignLeft
      cache: false
    }

    Text {
      visible: !!root.p.text
      width: root.width - 32
      text: root.p.text ?? ""
      textFormat: Text.PlainText
      wrapMode: Text.WrapAnywhere
      maximumLineCount: 12
      elide: Text.ElideRight
      color: Theme.fg
      font { family: Theme.font; pixelSize: Theme.small }
      renderType: Text.NativeRendering
    }

    Column {
      spacing: 3
      Repeater {
        model: root.p.rows ?? []
        delegate: Row {
          required property var modelData
          T { width: 9 * Theme.size * 0.6; text: modelData[0]; color: Theme.dim }
          T {
            width: root.width - 32 - 9 * Theme.size * 0.6
            text: String(modelData[1] ?? "")
            elide: Text.ElideRight
            color: String(modelData[1]).startsWith("yes") ? Theme.green : Theme.fg
          }
        }
      }
    }
  }
}
