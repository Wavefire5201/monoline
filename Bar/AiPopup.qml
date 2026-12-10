pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.Theme
import qs.Services
import qs.Widgets
import "../Helpers/Fmt.js" as Fmt
import "../Helpers/AiInfo.js" as AiInfo

// AI plan usage above the ai segment: a line per limit (session, weekly, model) with a meter, when it
// resets and the pace, from the collector's tooltip text.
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

  // One line per limit: provider (first row only), label, meter, %, reset, pace, other percentages.
  // Rows: {k: label, s: [[text, colour], ...]}.
  readonly property var rows: {
    const parsed = Ai.providers.map(p => ({ p, t: AiInfo.parse(p.tooltip), name: Ai.labels[p.id] ?? p.id }))
      .map(x => Object.assign(x, { name: x.p.ok ? x.t.title || x.name : x.name, b: x.t.rows.map(r => AiInfo.brief(r.rest)) }));
    const col = f => Math.max(0, ...parsed.map(x => Math.max(0, ...x.t.rows.map((r, i) => f(r, x.b[i]).length))));
    const pw = Math.max(0, ...parsed.map(x => x.name.length)) + 2;
    const lw = col(r => r.label) + 2, rw = col((r, b) => b.reset), aw = col((r, b) => b.pace);
    const out = [];
    for (const { p, t, name, b } of parsed) {
      if (!p.ok || !t.rows.length) {
        out.push({ k: name, s: [[name.padEnd(pw, " "), Theme.purple],
                                [p.ok ? t.notes.join(" · ") || "no limits" : String(p.tooltip || "unavailable").split("\n").join(" · "),
                                 p.ok ? Theme.dim : Theme.red]] });
        continue;
      }
      t.rows.forEach((r, i) => {
        const f = r.pct / 100, m = Fmt.meter(f, 6), x = b[i];
        out.push({ k: r.label, s: [[(i ? "" : name).padEnd(pw, " "), Theme.purple], [r.label.padEnd(lw, " "), Theme.dim],
                                   [m.on, root.level(f)], [m.off, Theme.faint], [" " + String(r.pct).padStart(3, " ") + "%", Theme.fg],
                                   ["  " + x.reset.padEnd(rw, " "), Theme.dim], [aw ? "  " + x.pace.padEnd(aw, " ") : "", Theme.dim],
                                   [x.extra.length ? "  " + x.extra.join(" ") : "", Theme.dim]] });
      });
      for (const n of t.notes) out.push({ k: "", s: [["".padEnd(pw, " "), Theme.dim], [n, Theme.dim]] });
    }
    return out;
  }

  HoverHandler { id: hover }

  HBox {
    id: box
    title: Ai.error ? "ai usage · " + Ai.error : "ai usage"
    padding: Theme.px(10)

    Column {
      spacing: Theme.px(2)
      Repeater {
        model: root.rows
        Row {
          id: line
          required property var modelData
          Repeater {
            model: line.modelData.s
            T { required property var modelData; text: modelData[0]; color: modelData[1] }
          }
        }
      }
    }
  }
}
