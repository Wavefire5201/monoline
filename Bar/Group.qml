pragma ComponentBehavior: Bound
import QtQuick
import qs.Theme

// One group of bar segments, created from a list of names (bar.comps). A hidden segment's slot takes
// no width. Separators face the middle of the bar: left group on the right of each segment, right
// group on the left.
Row {
  id: group
  required property var bar
  required property var names
  property string side: "right"
  height: Theme.barHeight

  Repeater {
    model: group.names.filter(n => n in group.bar.comps)
    delegate: Loader {
      id: slot
      required property string modelData
      sourceComponent: group.bar.comps[modelData]
      height: Theme.barHeight
      width: item && item.visible ? item.implicitWidth : 0
      opacity: group.bar.dragging === modelData ? 0.4 : 1
      property var mine: null
      onLoaded: {
        mine = item;
        if ("lineLeft" in item) { item.lineLeft = group.side === "right"; item.lineRight = group.side === "left"; }
        group.bar.register(modelData, item);
      }
      Component.onDestruction: if (mine) group.bar.unregister(modelData, mine)
    }
  }
}
