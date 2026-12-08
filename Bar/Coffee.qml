import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets

// "☕ on" keeps the screen awake (idle inhibitor lives on the bar window).
Seg {
  lineLeft: true
  interactive: true
  onClicked: Settings.coffee = !Settings.coffee

  T { text: "☕ "; color: Settings.coffee ? Theme.yellow : Theme.dim }
  T { text: Settings.coffee ? "on" : "off"; color: Settings.coffee ? Theme.yellow : Theme.dim }
}
