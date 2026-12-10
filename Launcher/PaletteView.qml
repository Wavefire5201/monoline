pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.Theme
import qs.Widgets

// Look "palette" (A's structure in B's skin): large prompt with a mode chip, sectioned rows with
// subtitles, image/link rows taller, and a footer naming the selection with "open ↵ │ actions ^l".
HBox {
  id: root
  required property var model
  required property var launcher
  readonly property alias input: input
  readonly property alias list: list
  readonly property alias wheel: wheel

  implicitWidth: Theme.px(780)
  implicitHeight: Theme.px(470)
  padding: 0
  title: model.actionsOpen ? "actions" : ""

  component Chip: Rectangle {
    property alias text: label.text
    implicitWidth: Math.max(22, label.implicitWidth + 10)
    implicitHeight: Theme.px(20)
    color: "transparent"
    border { width: 1; color: Theme.line }
    T { id: label; anchors.centerIn: parent; color: Theme.fg; font.pixelSize: Theme.small }
  }

  Column {
    anchors.fill: parent

    Item {
      id: prompt
      width: parent.width
      height: Theme.px(56)
      T { id: caret; x: Theme.px(20); anchors.verticalCenter: parent.verticalCenter; text: "❯"; color: Theme.green; font.pixelSize: Theme.size + 5 }
      TextInput {
        id: input
        anchors { left: caret.right; leftMargin: Theme.px(12); right: chip.left; rightMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
        text: root.model.query
        onTextEdited: root.model.query = text
        color: Theme.fg
        selectionColor: Theme.sel
        selectedTextColor: Theme.fg
        font { family: Theme.font; pixelSize: Theme.size + 5 }
        renderType: Text.NativeRendering
        cursorDelegate: Rectangle { width: Theme.px(2); color: Theme.green; visible: input.activeFocus }
        focus: true
        Keys.onPressed: e => root.launcher.handleKey(e)
        T {
          visible: input.text === ""
          text: root.model.placeholder
          color: Theme.faint
          font.pixelSize: Theme.size + 5
        }
      }
      Chip {
        id: chip
        anchors { right: parent.right; rightMargin: Theme.px(18); verticalCenter: parent.verticalCenter }
        text: root.model.modeName
      }
    }

    Rectangle { width: parent.width; height: 1; color: Theme.line2 }

    // Clipped inside its air, so a half-scrolled row never shows in the margins.
    Item {
      width: parent.width
      height: parent.height - prompt.height - footer.height - 2
      ListView {
        id: list
        x: Theme.px(8)
        y: Theme.px(4)
        width: parent.width - 2 * Theme.px(8)
        height: parent.height - Theme.px(4) - Theme.px(8)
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
        delegate: Column {
          id: row
          required property var modelData
          required property int index
          readonly property bool sel: index === list.selIndex
          readonly property bool tall: !!modelData.image
          readonly property bool header: !root.model.actionsOpen
              && (index === 0 || root.model.items[index - 1]?.section !== modelData.section)
          width: list.width - 16

          T {
            visible: row.header
            leftPadding: 12
            topPadding: 10
            bottomPadding: 4
            text: root.model.sectionNames[row.modelData.section] ?? row.modelData.section ?? ""
            color: Theme.dim
            font.pixelSize: Theme.small
          }

          Item {
            width: parent.width
            height: row.tall ? 64 : 38

            Rectangle { anchors.fill: parent; color: Theme.sel; visible: row.sel }
            Rectangle { width: Theme.px(2); height: parent.height; color: Theme.green; visible: row.sel }

            Image {
              id: thumb
              x: Theme.px(12)
              anchors.verticalCenter: parent.verticalCenter
              visible: row.tall
              source: row.modelData.image ?? ""
              width: Theme.px(92); height: Theme.px(52)
              sourceSize { width: Theme.px(184); height: Theme.px(104) }
              fillMode: Image.PreserveAspectCrop
              cache: false
              Rectangle { anchors.fill: parent; color: "transparent"; border { width: 1; color: Theme.line } }
            }
            ItemIcon {
              id: ic
              x: Theme.px(12)
              anchors.verticalCenter: parent.verticalCenter
              visible: !row.tall
              size: Theme.px(22)
              icon: row.modelData.icon ?? ""
              plate: row.modelData.kind === "link"
              glyph: row.modelData.glyph ?? (root.model.actionsOpen ? "›" : "")
            }
            Column {
              anchors { left: row.tall ? thumb.right : ic.right; leftMargin: Theme.px(12); right: kind.left; rightMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
              spacing: Theme.px(2)
              Row {
                width: parent.width
                spacing: Theme.px(10)
                T { id: ttl; text: row.modelData.title; color: Theme.fg; elide: Text.ElideRight; width: Math.min(implicitWidth, parent.width) }
                T {
                  visible: !row.tall && text !== ""
                  width: parent.width - ttl.width - 10
                  text: row.modelData.sub ?? ""
                  color: Theme.dim
                  elide: Text.ElideRight
                }
              }
              T { visible: row.tall; width: parent.width; text: row.modelData.sub ?? ""; color: Theme.dim; elide: Text.ElideRight }
            }
            T {
              id: kind
              anchors { right: parent.right; rightMargin: Theme.px(12); verticalCenter: parent.verticalCenter }
              text: row.modelData.key ?? row.modelData.badge ?? row.modelData.kind ?? ""
              color: Theme.dim
              font.pixelSize: Theme.small
            }
            MouseArea {
              anchors.fill: parent
              onClicked: {
                if (root.model.actionsOpen) root.model.actionSelected = row.index; else root.model.selected = row.index;
                root.launcher.activate();
              }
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

    Rectangle {
      id: footer
      width: parent.width
      height: Theme.px(38)
      color: Qt.darker(Theme.bg, 1.12)
      Row {
        x: Theme.px(16)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.px(8)
        ItemIcon { anchors.verticalCenter: parent.verticalCenter; icon: root.model.current?.icon ?? ""; glyph: root.model.current?.glyph ?? ""; plate: root.model.current?.kind === "link" }
        T { text: root.model.current?.title ?? ""; color: Theme.fg; width: Math.min(implicitWidth, 320); elide: Text.ElideRight }
      }
      Row {
        anchors { right: parent.right; rightMargin: Theme.px(16); verticalCenter: parent.verticalCenter }
        spacing: Theme.px(8)
        T { anchors.verticalCenter: parent.verticalCenter; text: root.model.actionsOpen ? "run" : (root.model.current?.actions?.[0]?.title ?? "open"); color: Theme.dim; font.pixelSize: Theme.small }
        Chip { anchors.verticalCenter: parent.verticalCenter; text: "↵" }
        Rectangle { width: 1; height: Theme.px(16); color: Theme.line; anchors.verticalCenter: parent.verticalCenter }
        T { anchors.verticalCenter: parent.verticalCenter; text: "actions"; color: Theme.dim; font.pixelSize: Theme.small }
        Chip { anchors.verticalCenter: parent.verticalCenter; text: "^l" }
        Rectangle { width: 1; height: Theme.px(16); color: Theme.line; anchors.verticalCenter: parent.verticalCenter }
        T { anchors.verticalCenter: parent.verticalCenter; text: "help"; color: Theme.dim; font.pixelSize: Theme.small }
        Chip { anchors.verticalCenter: parent.verticalCenter; text: "^/" }
      }
    }
  }
}
