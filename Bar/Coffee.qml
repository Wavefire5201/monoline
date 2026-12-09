import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets

// "☕ on" while the screen is kept awake (the idle inhibitor lives on the bar window); hidden when off.
// Turn it on from the launcher ("coffee on"); a click here turns it off.
Seg {
  lineLeft: true
  visible: Settings.coffee
  interactive: true
  onClicked: Settings.coffee = !Settings.coffee

  T { text: "☕ on"; color: Theme.yellow }
}
