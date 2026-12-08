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
  readonly property alias preview: previewPane

  implicitWidth: 920
  implicitHeight: 440
  padding: 0
  title: model.actionsOpen ? "actions" : model.modeName

  Row {
    anchors.fill: parent

    Column {
      id: left
      width: Math.round(parent.width * 0.54)
      height: parent.height

      Item {
        id: prompt
        width: parent.width
        height: 42
        T { id: caret; x: 14; anchors.verticalCenter: parent.verticalCenter; text: "❯"; color: Theme.green; font.pixelSize: Theme.size + 2 }
        TextInput {
          id: input
          anchors { left: caret.right; leftMargin: 8; right: count.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
          text: root.model.query
          onTextEdited: root.model.query = text
          color: Theme.fg
          selectionColor: Theme.sel
          selectedTextColor: Theme.fg
          font { family: Theme.font; pixelSize: Theme.size + 2 }
          renderType: Text.NativeRendering
          cursorDelegate: Rectangle { width: 8; color: Theme.fg; visible: input.activeFocus }
          focus: true
          Keys.onPressed: e => root.launcher.handleKey(e)
        }
        T {
          id: count
          anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
          text: `${root.model.items.length}/${root.model.total}`
          color: Theme.dim
          font.pixelSize: Theme.small
        }
      }

      Rectangle { width: parent.width; height: 1; color: Theme.line2 }

      ListView {
        id: list
        width: parent.width
        height: parent.height - prompt.height - footer.height - 2
        topMargin: 6
        bottomMargin: 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // ScriptModel keeps delegates (and their icons) for items that survive a keystroke.
        model: ScriptModel { values: root.model.actionsOpen ? root.model.actions : root.model.items; objectProp: "id" }
        // From the model, not currentIndex: ScriptModel resets currentIndex while `selected` stays 0.
        readonly property int selIndex: root.model.actionsOpen ? root.model.actionSelected : root.model.selected
        onSelIndexChanged: positionViewAtIndex(selIndex, ListView.Contain)
        onCountChanged: positionViewAtIndex(selIndex, ListView.Contain)
        delegate: Item {
          id: row
          required property var modelData
          required property int index
          readonly property bool sel: index === list.selIndex
          width: list.width
          height: 28

          Rectangle { anchors.fill: parent; color: Theme.sel; visible: row.sel }
          Rectangle { width: 2; height: parent.height; color: Theme.green; visible: row.sel }

          ItemIcon {
            id: ic
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            icon: row.modelData.icon ?? ""
            glyph: row.modelData.glyph ?? (root.model.actionsOpen ? "›" : "")
          }
          T {
            anchors { left: ic.right; leftMargin: 10; right: kind.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
            text: row.modelData.title
            elide: Text.ElideRight
            color: row.sel ? Theme.fg : Qt.lighter(Theme.dim, 1.25)
          }
          T {
            id: kind
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            text: row.modelData.kind ?? ""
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

      Rectangle { width: parent.width; height: 1; color: Theme.line2 }

      Item {
        id: footer
        width: parent.width
        height: 32
        Row {
          x: 14
          anchors.verticalCenter: parent.verticalCenter
          Repeater {
            model: [["↵", "open"], ["^k", "actions"], ["tab", "mode"], ["esc", root.model.actionsOpen ? "back" : "close"]]
            delegate: Row {
              required property var modelData
              T { text: modelData[0]; color: Theme.green; font.pixelSize: Theme.small }
              T { text: " " + modelData[1] + "   "; color: Theme.dim; font.pixelSize: Theme.small }
            }
          }
        }
      }
    }

    Rectangle { width: 1; height: parent.height; color: Theme.line }

    Preview {
      id: previewPane
      width: parent.width - left.width - 1
      height: parent.height
      item: root.model.current
    }
  }
}
