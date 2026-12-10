pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.Theme
import qs.Widgets

// Look "fzf" (B original): "❯ query  3/214" + result list on the left, preview pane on the right,
// key hints at the bottom, inside a green hairline box titled with the mode.
HBox {
  id: root
  required property var model
  required property var launcher
  readonly property alias input: input
  readonly property alias list: list
  readonly property alias wheel: wheel
  readonly property alias preview: previewPane

  implicitWidth: Theme.px(920)
  // Whole rows only: prompt, rule, 12 rows inside the list margins, rule, footer, frame.
  implicitHeight: ttlHalf + 2 + Theme.px(42) + 1 + 2 * Theme.px(6) + 12 * Theme.px(28) + 1 + Theme.px(32)
  padding: 0
  title: model.actionsOpen ? "actions" : model.modeName

  Row {
    anchors.fill: parent

    Column {
      id: results
      width: Math.round(parent.width * 0.54)
      height: parent.height

      Item {
        id: prompt
        width: parent.width
        height: Theme.px(42)
        T { id: caret; x: Theme.px(14); anchors.verticalCenter: parent.verticalCenter; text: "❯"; color: Theme.green; font.pixelSize: Theme.size + 2 }
        TextInput {
          id: input
          anchors { left: caret.right; leftMargin: Theme.px(8); right: count.left; rightMargin: Theme.px(8); verticalCenter: parent.verticalCenter }
          text: root.model.query
          onTextEdited: root.model.query = text
          color: Theme.fg
          selectionColor: Theme.sel
          selectedTextColor: Theme.fg
          font { family: Theme.font; pixelSize: Theme.size + 2 }
          renderType: Text.NativeRendering
          cursorDelegate: Rectangle { width: Theme.px(8); color: Theme.fg; visible: input.activeFocus }
          focus: true
          Keys.onPressed: e => root.launcher.handleKey(e)
        }
        T {
          id: count
          anchors { right: parent.right; rightMargin: Theme.px(14); verticalCenter: parent.verticalCenter }
          text: `${root.model.items.length}/${root.model.total}`
          color: Theme.dim
          font.pixelSize: Theme.small
        }
      }

      Rectangle { width: parent.width; height: 1; color: Theme.line2 }

      // The list clips to whole rows; its air above and below stays empty while scrolling.
      Item {
        width: parent.width
        height: parent.height - prompt.height - footer.height - 2
        ListView {
          id: list
          y: Theme.px(6)
          width: parent.width
          height: parent.height - 2 * Theme.px(6)
          clip: true
          boundsBehavior: Flickable.StopAtBounds
          interactive: false  // wheel goes through SmoothWheel
          // ScriptModel keeps delegates (and their icons) for items that survive a keystroke.
          model: ScriptModel { values: root.model.actionsOpen ? root.model.actions : root.model.items; objectProp: "id" }
          // From the model, not currentIndex: ScriptModel resets currentIndex while `selected` stays 0.
          readonly property int selIndex: root.model.actionsOpen ? root.model.actionSelected : root.model.selected
          onSelIndexChanged: positionViewAtIndex(selIndex, ListView.Contain)
          onCountChanged: positionViewAtIndex(selIndex, ListView.Contain)
          SmoothWheel { id: wheel; view: list; step: Theme.px(28) * 3 }
          delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool sel: index === list.selIndex
            width: list.width
            height: Theme.px(28)

            Rectangle { anchors.fill: parent; color: Theme.sel; visible: row.sel }
            Rectangle { width: Theme.px(2); height: parent.height; color: Theme.green; visible: row.sel }

            ItemIcon {
              id: ic
              x: Theme.px(14)
              anchors.verticalCenter: parent.verticalCenter
              icon: row.modelData.icon ?? ""
              plate: row.modelData.kind === "link"
              glyph: row.modelData.glyph ?? (root.model.actionsOpen ? "›" : "")
            }
            T {
              anchors { left: ic.right; leftMargin: Theme.px(10); right: kind.left; rightMargin: Theme.px(10); verticalCenter: parent.verticalCenter }
              text: row.modelData.title
              elide: Text.ElideRight
              color: Theme.fg
            }
            T {
              id: kind
              anchors { right: parent.right; rightMargin: Theme.px(14); verticalCenter: parent.verticalCenter }
              text: row.modelData.key ?? row.modelData.badge ?? row.modelData.kind ?? ""
              color: Theme.dim
            }
            MouseArea {
              anchors.fill: parent
              onClicked: {
                if (root.model.actionsOpen) root.model.actionSelected = row.index; else root.model.selected = row.index;
                root.launcher.activate();
              }
            }
          }
          T {
            anchors.centerIn: parent
            visible: list.count === 0
            text: root.model.query ? "no matches" : "nothing here"
            color: Theme.faint
          }
        }
      }

      Rectangle { width: parent.width; height: 1; color: Theme.line2 }

      Item {
        id: footer
        width: parent.width
        height: Theme.px(32)
        Row {
          x: Theme.px(14)
          anchors.verticalCenter: parent.verticalCenter
          Repeater {
            model: [["↵", root.model.actionsOpen ? "run" : (root.model.current?.actions?.[0]?.title ?? "open")], ["^l", "actions"], ["tab", "mode"],
                    ["^/", "help"], ["esc", root.model.actionsOpen ? "back" : "close"]]
            delegate: Row {
              id: hint
              required property var modelData
              T { text: hint.modelData[0]; color: Theme.green; font.pixelSize: Theme.small }
              T { text: " " + hint.modelData[1] + "   "; color: Theme.dim; font.pixelSize: Theme.small }
            }
          }
        }
      }
    }

    Rectangle { width: 1; height: parent.height; color: Theme.line }

    Preview {
      id: previewPane
      width: parent.width - results.width - 1
      height: parent.height
      item: root.model.current
    }
  }
}
