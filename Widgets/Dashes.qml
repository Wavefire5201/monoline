pragma ComponentBehavior: Bound
import QtQuick
import qs.Theme

// A dashed hairline `span` px wide.
Row {
  property real span: parent?.width ?? 0
  spacing: Theme.px(3)
  Repeater {
    model: Math.max(0, Math.floor(parent.span / (Theme.px(4) + Theme.px(3))))
    Rectangle { width: Theme.px(4); height: 1; color: Theme.line }
  }
}
