pragma ComponentBehavior: Bound
import QtQuick
import qs.Theme
import qs.Widgets

// fzf look, right pane. Content on top, "key  value" details pinned to the bottom (Raycast-style).
//   link:  OG banner (cropped to 1.91:1), favicon + title (2 lines), url, description
//   image: the image, as large as the pane allows
//   else:  icon + title + sub, then the text (filling the space above the details)
// preview = {kind, title, sub, rows: [[key, value]], image, imageW, imageH, text}
Item {
  id: root
  property var item: null
  readonly property var p: item?.preview ?? {}
  readonly property string kind: p.kind ?? ""
  readonly property int m: Theme.px(16)
  readonly property int inner: width - 2 * m
  readonly property var rows: p.rows ?? []
  clip: true

  // Test hook: the header stays inside the pane (long URLs, page titles, qalc answers).
  function fits(): bool {
    return Math.max(head.mapToItem(root, head.paintedWidth, 0).x, sub.mapToItem(root, sub.paintedWidth, 0).x) <= root.width - Theme.px(16);
  }

  Column {
    id: content
    x: root.m
    y: root.m
    width: root.inner
    spacing: Theme.px(10)

    // Link banner: full width, cropped like a social card.
    Image {
      id: banner
      visible: root.kind === "link" && status === Image.Ready
      source: root.kind === "link" ? (root.p.image ?? "") : ""
      width: parent.width
      height: visible ? Math.round(Math.min(width / 1.91, Theme.px(190))) : 0
      sourceSize.width: width  // decode near display size (OG images are often 1200 px+)
      fillMode: Image.PreserveAspectCrop
      clip: true
      cache: false
    }

    // Image entry: as big as fits above the details.
    Image {
      id: shot
      visible: root.kind === "image" && status === Image.Ready
      source: root.kind === "image" ? (root.p.image ?? "") : ""
      readonly property real room: details.y - root.m - 2 * content.spacing - headRow.height
      readonly property real aspect: (root.p.imageH ?? 1) / Math.max(1, root.p.imageW ?? 1)
      width: parent.width
      height: visible ? Math.max(0, Math.round(Math.min(room, width * aspect))) : 0
      sourceSize { width: parent.width; height: Math.max(1, Math.round(room)) }
      fillMode: Image.PreserveAspectFit
      horizontalAlignment: Image.AlignLeft
      cache: false
    }

    Row {
      id: headRow
      spacing: Theme.px(12)
      visible: !!root.item
      ItemIcon {
        id: icon
        anchors.verticalCenter: parent.verticalCenter
        size: root.kind === "link" ? Theme.px(20) : Theme.px(40)
        icon: root.item?.icon ?? ""
        plate: root.item?.kind === "link"
        glyph: root.item?.glyph ?? ""
      }
      Column {
        anchors.verticalCenter: parent.verticalCenter
        width: root.inner - icon.width - headRow.spacing
        T {
          id: head
          width: parent.width
          text: root.p.title ?? root.item?.title ?? ""
          font.pixelSize: Theme.size + 2
          wrapMode: root.kind === "link" ? Text.Wrap : Text.NoWrap
          maximumLineCount: 2
          elide: Text.ElideRight
        }
        T { id: sub; width: parent.width; elide: Text.ElideMiddle; text: root.p.sub ?? ""; color: Theme.dim; visible: text !== "" }
      }
    }

    Dashes { span: root.inner; visible: root.kind !== "link" && root.kind !== "image" && !!root.p.text }
  }

  // A link's description: a few lines under the title.
  Text {
    x: root.m
    y: content.y + content.height + content.spacing
    width: root.inner
    visible: root.kind === "link" && !!root.p.text
    text: root.kind === "link" ? (root.p.text ?? "") : ""
    textFormat: Text.PlainText
    wrapMode: Text.Wrap
    maximumLineCount: 4
    elide: Text.ElideRight
    color: Theme.dim
    font { family: Theme.font; pixelSize: Theme.small }
    renderType: Text.NativeRendering
  }

  // A text entry: fills the room above the details.
  Text {
    id: body
    x: root.m
    y: content.y + content.height + content.spacing
    width: root.inner
    height: Math.max(0, details.y - y - content.spacing)
    visible: root.kind !== "link" && !!root.p.text
    // The pane shows ~30 lines: laying out all 8 KB per selection change cost a frame.
    text: root.kind !== "link" ? String(root.p.text ?? "").slice(0, 2500) : ""
    textFormat: Text.PlainText
    wrapMode: Text.WrapAnywhere
    elide: Text.ElideRight
    clip: true
    color: Theme.fg
    font { family: Theme.font; pixelSize: Theme.small }
    renderType: Text.NativeRendering
  }

  // Details, bottom-aligned: source, copied, type, then counts / dimensions / site.
  Column {
    id: details
    x: root.m
    y: root.rows.length ? root.height - root.m - height : root.height
    width: root.inner
    spacing: Theme.px(3)
    visible: root.rows.length > 0
    Dashes { span: root.inner }
    Item { width: 1; height: Theme.px(4) }
    Repeater {
      model: root.rows
      delegate: Row {
        id: field
        required property var modelData
        T { width: 11 * Theme.size * 0.6; text: field.modelData[0]; color: Theme.dim }
        T {
          width: root.inner - 11 * Theme.size * 0.6
          text: String(field.modelData[1] ?? "")
          elide: Text.ElideMiddle
          color: String(field.modelData[1]).startsWith("yes") ? Theme.green : Theme.fg
        }
      }
    }
  }
}
