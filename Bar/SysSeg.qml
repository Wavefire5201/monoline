import QtQuick
import qs.Theme
import qs.Services
import qs.Widgets
import "../Helpers/Fmt.js" as Fmt

// "cpu ▂▃▂▅▂ 9%  mem 41%"
Seg {
  lineLeft: true
  T { text: "cpu "; color: Theme.dim }
  T { text: Fmt.spark(Sys.cpuHistory); color: Theme.aqua }
  T { text: " " + Math.round(Sys.cpu) + "%" }
  T { text: "  mem "; color: Theme.dim }
  T { text: Math.round(Sys.mem) + "%" }
}
