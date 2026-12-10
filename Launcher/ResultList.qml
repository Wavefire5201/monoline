import QtQuick
import Quickshell
import qs.Theme
import qs.Widgets

// The launcher's list in both looks: the results or, after ^l, the selected entry's actions.
// Each look gives the delegate.
ListView {
  id: list
  required property var launcherModel
  readonly property alias wheel: wheel
  // From the model, not currentIndex: ScriptModel resets currentIndex while `selected` stays 0.
  readonly property int selIndex: launcherModel.actionsOpen ? launcherModel.actionSelected : launcherModel.selected

  clip: true
  boundsBehavior: Flickable.StopAtBounds
  interactive: false  // wheel goes through SmoothWheel
  // ScriptModel keeps delegates (and their icons) for items that survive a keystroke.
  model: ScriptModel { values: list.launcherModel.actionsOpen ? list.launcherModel.actions : list.launcherModel.items; objectProp: "id" }
  onSelIndexChanged: positionViewAtIndex(selIndex, ListView.Contain)
  onCountChanged: positionViewAtIndex(selIndex, ListView.Contain)
  SmoothWheel { id: wheel; view: list; step: Theme.px(28) * 3 }
}
