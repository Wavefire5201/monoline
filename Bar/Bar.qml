pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Theme
import qs.Services

// Full-width bottom bar: three groups of segments (barLeft, barCenter, barRight in settings), 1px
// hairline on top. Only listed segments are created, so a hidden one costs nothing.
PanelWindow {
  id: panel

  required property var modelData
  screen: modelData
  // This screen's Hyprland monitor: workspaces and the title follow it when there are several.
  readonly property var monitor: Hyprland.monitorFor(modelData)

  anchors { bottom: true; left: true; right: true }
  implicitHeight: Theme.barHeight + 1
  // Slightly see-through; the hairline and the text stay solid. barOpacity in settings.json.
  color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, Math.max(0.3, Math.min(1, Settings.barOpacity)))
  WlrLayershell.namespace: "monoline-bar"
  WlrLayershell.layer: WlrLayer.Top

  // Loaded segments by name (absent when not in any list).
  property var segs: ({})
  readonly property var title: segs.title ?? null
  readonly property var tray: segs.tray ?? null
  readonly property var clock: segs.clock ?? null
  readonly property var sys: segs.sys ?? null
  readonly property var ai: segs.ai ?? null
  readonly property var volume: segs.volume ?? null
  readonly property var privacy: segs.privacy ?? null
  readonly property alias rightGroup: rightSide
  // Which segments show, by name. A binding, so a hidden segment's destroyed item drops out at once.
  readonly property var segments: {
    const out = {};  // QML's JS has no Object.fromEntries
    for (const n of Settings.segmentNames) out[n] = !!segs[n]?.visible;
    return out;
  }
  readonly property alias centerGroup: centerSide
  signal openHistory()
  signal openMenu(string path)

  // Dragging moves a segment. The drop goes in the gap nearest the pointer: between two shown
  // segments, at either end of a group (past its hidden ones too), or into an empty group at its home
  // (left edge, middle, right edge). Returns {side, index, x}: index in that side's list with the dragged segment taken out.
  property string dragging: ""
  property var drop: null
  function box(name: string): var {
    const it = panel.segs[name];
    if (!it?.visible || it.width <= 0) return null;
    const p = it.mapToItem(content, 0, 0);
    return [p.x, p.x + it.width];
  }
  function segmentAt(x: real): string {
    for (const n in panel.segs) { const b = panel.box(n); if (b && x >= b[0] && x < b[1]) return n; }
    return "";
  }
  function dropAt(name: string, x: real): var {
    let best = null;
    for (const [side, g, home] of [["left", leftSide, 0], ["center", centerSide, content.width / 2], ["right", rightSide, content.width]]) {
      const full = g.names.filter(n => n !== name);
      const shown = full.filter(n => panel.box(n));
      const gaps = [];
      if (!shown.length) gaps.push([home, full.length]);
      else {
        const b = shown.map(n => panel.box(n));
        gaps.push([b[0][0], 0]);
        for (let i = 1; i < shown.length; i++) gaps.push([(b[i - 1][1] + b[i][0]) / 2, full.indexOf(shown[i])]);
        gaps.push([b[b.length - 1][1], full.length]);
      }
      for (const [gx, index] of gaps) if (!best || Math.abs(gx - x) < best.d) best = { d: Math.abs(gx - x), side, index, x: gx };
    }
    return best;
  }
  function place(name: string, x: real): void { const d = panel.dropAt(name, x); if (d) Settings.placeSegment(name, d.side, d.index); }

  // Live items by name, newest last. A move between groups can build a segment twice and destroy the
  // copies in any order, so each item takes out only itself and the newest live one stays registered.
  property var loaded: ({})
  function register(name: string, item: var): void {
    const l = Object.assign({}, panel.loaded);
    l[name] = (l[name] ?? []).filter(x => x !== item).concat([item]);
    panel.loaded = l;
    panel.sync(name);
  }
  function unregister(name: string, item: var): void {
    const l = Object.assign({}, panel.loaded);
    l[name] = (l[name] ?? []).filter(x => x !== item);
    panel.loaded = l;
    panel.sync(name);
  }
  function sync(name: string): void {
    const s = Object.assign({}, panel.segs), list = panel.loaded[name] ?? [];
    if (list.length) s[name] = list[list.length - 1]; else delete s[name];
    panel.segs = s;
  }

  // The one popup on this bar ("sys", "ai", "privacy", "calendar", "tray", "history"), so two never
  // show at once. Hover opens one after a short delay; moving onto another segment while one shows
  // switches at once. A pinned one (clicked, the calendar, a tray menu, notification history) stays
  // until it closes, and hover opens nothing over it.
  property string popup: ""
  property bool pinned: false
  property string pending: ""
  function hover(name: string, inside: bool): void {
    if (inside) {
      if (panel.popup === name) { leaveTimer.stop(); return; }
      if (panel.pinned) return;
      if (panel.popup !== "") { leaveTimer.stop(); panel.popup = name; return; }
      panel.pending = name;
      enterTimer.restart();
    } else {
      if (panel.pending === name) { enterTimer.stop(); panel.pending = ""; }
      if (panel.popup === name && !panel.pinned) leaveTimer.restart();
    }
  }
  // Click: pin this popup, or close it if it is the pinned one.
  function pin(name: string): void {
    enterTimer.stop(); leaveTimer.stop(); panel.pending = "";
    if (panel.popup === name && panel.pinned) panel.closePopup(name);
    else { panel.popup = name; panel.pinned = true; }
  }
  function closePopup(name: string): void { if (panel.popup === name) { panel.popup = ""; panel.pinned = false; } }
  Timer { id: enterTimer; interval: 250; onTriggered: { panel.popup = panel.pending; panel.pinned = false; panel.pending = ""; } }
  Timer { id: leaveTimer; interval: 300; onTriggered: if (!panel.pinned) panel.popup = "" }
  Connections {
    target: Notifs
    function onHistoryOpenChanged() { if (Notifs.historyOpen) { panel.popup = "history"; panel.pinned = true; } else panel.closePopup("history"); }
  }

  // released: monoline kill drops the inhibitor before quitting. Quickshell 0.3.2 can segfault deleting a
  // live one at exit, and its crash recovery then starts a second bar.
  property bool released: false
  readonly property alias inhibiting: inhibitor.enabled
  IdleInhibitor { id: inhibitor; window: panel; enabled: Settings.coffee && !panel.released }

  Component { id: cWorkspaces; Workspaces { monitor: panel.monitor } }
  Component { id: cMedia; MediaSeg {} }
  Component { id: cTitle; Title { monitor: panel.monitor; maxWidth: Math.min(700, Math.max(0, rightSide.x - leftSide.width - 48 - centerSide.othersWidth)) } }
  Component { id: cTray; Tray { barWindow: panel } }
  Component { id: cPrivacy; PrivacySeg { barWindow: panel } }
  Component { id: cAi; AiSeg { barWindow: panel } }
  Component { id: cSys; SysSeg { barWindow: panel } }
  Component { id: cNetwork; NetworkSeg {} }
  Component { id: cBattery; BatterySeg {} }
  Component { id: cBt; BtSeg { onOpenMenu: panel.openMenu("bluetooth") } }
  Component { id: cBrightness; BrightnessSeg { onOpenMenu: panel.openMenu("brightness") } }
  Component { id: cVolume; Volume {} }
  Component { id: cCoffee; Coffee {} }
  Component { id: cNotif; NotifSeg { onOpenHistory: panel.openHistory() } }
  Component { id: cClock; Clock { barWindow: panel } }
  readonly property var comps: ({ workspaces: cWorkspaces, media: cMedia, title: cTitle, tray: cTray, privacy: cPrivacy, ai: cAi,
                                   sys: cSys, network: cNetwork, battery: cBattery, bt: cBt, brightness: cBrightness, volume: cVolume, coffee: cCoffee,
                                   notif: cNotif, clock: cClock })

  // Top hairline, under the content so the tray sweep can light it.
  Rectangle {
    width: parent.width
    height: 1
    color: Theme.line
  }

  Item {
    id: content
    y: 1
    width: parent.width
    height: Theme.barHeight

    Group { id: leftSide; bar: panel; names: Settings.barLeft; side: "left" }

    // Centred on the bar, but never over the side groups.
    Group {
      id: centerSide
      bar: panel
      names: Settings.barCenter
      side: "center"
      // The other centre segments, summed from themselves: never from this row's width, which holds the
      // title. That fed the title's width back into its own limit, and a cut-off title could bounce
      // between two widths for ever inside one frame (the bar froze at 100% CPU).
      readonly property real othersWidth: names.reduce((w, n) => w + (n !== "title" && panel.segs[n]?.visible ? panel.segs[n].implicitWidth : 0), 0)
      x: Math.max(leftSide.width + 24, Math.min((content.width - implicitWidth) / 2, rightSide.x - 24 - implicitWidth))
    }

    Group { id: rightSide; bar: panel; names: Settings.barRight; anchors.right: parent.right }

    // Drag a segment to move it. On the segments' parent the handler only watches a press, so a click
    // still reaches the segment; past the drag threshold it takes the press over (the segment sees a
    // cancel, not a click) and the drop line follows the pointer.
    DragHandler {
      id: mover
      target: null
      yAxis.enabled: false
      acceptedButtons: Qt.LeftButton
      cursorShape: active ? Qt.ClosedHandCursor : Qt.ArrowCursor
      property real at: 0
      onActiveChanged: {
        if (active) {
          panel.dragging = panel.segmentAt(centroid.pressPosition.x);
          at = centroid.position.x;
          panel.drop = panel.dragging ? panel.dropAt(panel.dragging, at) : null;
        } else {
          if (panel.dragging) panel.place(panel.dragging, at);
          panel.dragging = "";
          panel.drop = null;
        }
      }
      onCentroidChanged: if (active && panel.dragging) { at = centroid.position.x; panel.drop = panel.dropAt(panel.dragging, at); }
    }
    Rectangle {
      visible: !!panel.drop
      x: Math.round((panel.drop?.x ?? 0) - 1)
      width: 2
      height: parent.height
      color: Theme.green
    }
  }
}
