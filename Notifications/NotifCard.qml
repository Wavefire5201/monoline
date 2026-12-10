pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.Notifications
import qs.Theme
import qs.Services
import qs.Widgets
import "../Helpers/Markup.js" as Markup

// One notification: "vesktop · 21:04" cut into the border, summary in aqua, body, then its actions
// ("reply  dismiss"). Clicking the body runs the default action. keys: the actions read "[r] reply"
// because keys reach this card (the selected one in history); toasts never get the keyboard.
HBox {
  id: card
  required property Notification n
  property int maxLines: 4
  property bool keys: false
  property bool showActions: true
  property bool selected: true
  // Test hook: the actions row as shown.
  readonly property string actionText: card.keyed.concat([{ key: "d", label: "dismiss" }]).map(k => card.keys ? `[${k.key}] ${k.label}` : k.label).join("  ")
  signal done()

  // [{key, label, action}] — key is the first free letter of the label; "d" is dismiss, and history
  // keeps j/k (move), c (clear) and n (dnd) for itself.
  readonly property var keyed: {
    const used = new Set(["d", "j", "k", "c", "n"]);
    const out = [];
    for (const a of n?.actions ?? []) {
      if (a.identifier === "default") continue;
      const label = a.text || a.identifier;
      const key = [...label.toLowerCase()].find(c => /[a-z0-9]/.test(c) && !used.has(c)) ?? "";
      used.add(key);
      out.push({ key, label: label.toLowerCase(), action: a });
    }
    return out;
  }

  function invoke(key: string): bool {
    if (key === "d") { n.dismiss(); card.done(); return true; }
    const k = card.keyed.find(k => k.key === key);
    if (!k) return false;
    k.action.invoke();
    card.done();
    return true;
  }

  function activate(): void {
    const def = (n?.actions ?? []).find(a => a.identifier === "default");
    if (def) def.invoke();
    card.done();
  }

  title: [n?.appName.toLowerCase(), Notifs.time(n) || "now"].filter(Boolean).join(" · ")
  accent: Notifs.critical(n) ? Theme.red : card.selected ? Theme.aqua : Theme.line2
  titleColor: Notifs.critical(n) ? Theme.red : card.selected ? Theme.aqua : Theme.dim

  Row {
    width: parent.width
    spacing: Theme.px(10)

    Image {
      id: img
      visible: status === Image.Ready
      source: Notifs.imageSource(card.n)
      width: visible ? 40 : 0
      height: Theme.px(40)
      sourceSize { width: Theme.px(80); height: Theme.px(80) }
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
    }

    Column {
      width: parent.width - (img.visible ? img.width + Theme.px(10) : 0)
      spacing: Theme.px(6)

      Text {
        width: parent.width
        textFormat: Text.StyledText
        wrapMode: Text.Wrap
        maximumLineCount: card.maxLines
        elide: Text.ElideRight
        font { family: Theme.font; pixelSize: Theme.size }
        renderType: Text.NativeRendering
        color: Theme.fg
        linkColor: Theme.aqua
        // Summary is plain text; the body keeps b/i/u/br and http(s) links only (see Helpers/Markup.js).
        text: `<font color="${Theme.aqua}">${Markup.escapeHtml(card.n?.summary)}</font>` + (card.n?.body ? " " + Markup.body(card.n.body) : "")
        onLinkActivated: link => Qt.openUrlExternally(link)
        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.LeftButton
          cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor
          onClicked: e => {
            const link = parent.linkAt(e.x, e.y);
            if (link) Qt.openUrlExternally(link); else card.activate();
          }
        }
      }

      Row {
        visible: card.showActions
        spacing: Theme.px(14)
        Repeater {
          model: card.keyed.concat([{ key: "d", label: "dismiss" }])
          delegate: T {
            required property var modelData
            text: card.keys ? `[${modelData.key}] ${modelData.label}` : modelData.label
            color: hover.containsMouse ? Theme.fg : Theme.dim
            MouseArea {
              id: hover
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: card.invoke(parent.modelData.key)
            }
          }
        }
      }
    }
  }
}
