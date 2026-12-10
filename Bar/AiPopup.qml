pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.Theme
import qs.Services
import qs.Widgets
import "../Helpers/Fmt.js" as Fmt
import "../Helpers/AiInfo.js" as AiInfo

// AI plan usage above the ai segment: per provider, a meter for each limit (session, weekly, model)
// with when it resets and the pace, from the collector's tooltip text.
PopupWindow {
  id: root
  required property var barWindow
  required property Item anchorItem
  property bool open: false
  readonly property bool hovered: hover.hovered

  onOpenChanged: if (open) { anchor.rect.x = Math.round(anchorItem.mapToItem(null, 0, 0).x); anchor.rect.y = 1; }

  visible: open
  color: "transparent"
  implicitWidth: box.implicitWidth
  implicitHeight: box.implicitHeight
  anchor.window: barWindow
  anchor.rect.width: 1 // qmllint disable unqualified
  anchor.rect.height: 1
  anchor.edges: Edges.Top | Edges.Left
  anchor.gravity: Edges.Top | Edges.Right
  anchor.adjustment: PopupAdjustment.Slide

  function level(f: real): color { return f > 0.9 ? Theme.red : f > 0.75 ? Theme.yellow : Theme.green; }

  // Rows: {k: label, head: bool, s: [[text, colour], ...]}.
  readonly property var rows: {
    const out = [];
    const parsed = Ai.providers.map(p => ({ p, t: AiInfo.parse(p.tooltip) }));
    const w = Math.max(7, ...parsed.map(x => Math.max(0, ...x.t.rows.map(r => r.label.length))));
    for (const { p, t } of parsed) {
      if (!p.ok) {
        out.push({ k: Ai.labels[p.id] ?? p.id, head: true, s: [] },
                 { k: "", s: [[String(p.tooltip || "unavailable").split("\n").join(" · "), Theme.red]] });
        continue;
      }
      out.push({ k: t.title || (Ai.labels[p.id] ?? p.id), head: true, s: [] });
      for (const r of t.rows) {
        const f = r.pct / 100, m = Fmt.meter(f, 10);
        out.push({ k: r.label, s: [[r.label.padEnd(w + 2, " "), Theme.dim], [m.on, root.level(f)], [m.off, Theme.faint],
                                   [(" " + r.pct).slice(-4) + "%", Theme.fg],
                                   [r.rest.length ? "  · " + r.rest.join(" · ") : "", Theme.dim]] });
      }
      for (const n of t.notes) out.push({ k: "", s: [[n, Theme.dim]] });
    }
    return out;
  }

  HoverHandler { id: hover }

  HBox {
    id: box
    title: Ai.error ? "ai usage · " + Ai.error : "ai usage"
    padding: Theme.px(14)

    Column {
      spacing: Theme.px(4)
      Repeater {
        model: root.rows
        Row {
          id: line
          required property var modelData
          required property int index
          T {
            visible: !!line.modelData.head
            topPadding: line.index > 0 ? Theme.px(6) : 0
            text: line.modelData.k
            color: Theme.purple
          }
          Repeater {
            model: line.modelData.s
            T { required property var modelData; text: modelData[0]; color: modelData[1] }
          }
        }
      }
    }
  }
}
