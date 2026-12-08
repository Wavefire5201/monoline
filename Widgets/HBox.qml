import QtQuick
import qs.Theme

// The B box: 1px accent border with the title cut into the top edge ("── vesktop · now ──").
Item {
  id: root
  property string title: ""
  property color accent: Theme.green
  property color titleColor: accent
  property int padding: Theme.px(12)
  default property alias content: body.data
  // Items cut into the top edge at the right, like the title on the left ("── [c] clear ──┐").
  property alias trailing: trail.data
  // The border runs through the middle of the title's lowercase letters (baseline minus half the
  // x-height), not the middle of its line box, which sits ~2 px lower and makes the title look raised.
  readonly property real ttlHalf: title === "" ? 0 : Math.round(ttl.baselineOffset - fm.xHeight / 2) - 1  // hinted glyphs sit 1 px above baselineOffset
  FontMetrics { id: fm; font: ttl.font }

  // Whole pixels, or a fractional child height pushes the bottom border off the window.
  implicitWidth: Math.ceil(body.implicitWidth) + padding * 2 + 2
  implicitHeight: ttlHalf + Math.ceil(body.implicitHeight) + padding * 2 + 2

  Rectangle {
    id: frame
    anchors { fill: parent; topMargin: root.ttlHalf }
    color: Theme.bg
    border { width: 1; color: root.accent }
  }

  Rectangle {
    visible: root.title !== ""
    x: Theme.px(14)
    width: ttl.implicitWidth + 12
    height: ttl.implicitHeight
    color: Theme.bg
    T { id: ttl; anchors.centerIn: parent; text: root.title; color: root.titleColor }
  }

  Rectangle {
    visible: trail.children.length > 0
    x: root.width - Theme.px(14) - width
    width: trail.implicitWidth + 12
    height: ttl.implicitHeight
    color: Theme.bg
    Row { id: trail; anchors.centerIn: parent; spacing: Theme.px(14) }
  }

  // Inside the 1 px border even with padding 0, so full-width content (footers, rules) never covers it.
  Item {
    id: body
    x: root.padding + 1
    y: root.ttlHalf + root.padding + 1
    width: root.width - root.padding * 2 - 2
    height: root.height - y - root.padding - 1
    implicitWidth: childrenRect.width
    implicitHeight: childrenRect.height
  }
}
