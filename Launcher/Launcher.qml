pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Services

// The launcher window. Created on first open (shell.qml's LazyLoader), then kept mapped: closed, it draws
// nothing, takes no input and no keyboard, so opening is a 1 ms repaint. (Unmapping and remapping costs
// ~25 ms with the threaded render loop.) qalc still stops on close (model.end()). Sized to its look, not
// full-screen: a transparent full-screen surface would cost ~14 MB per buffer. A click elsewhere closes it.
PanelWindow {
  id: root
  property alias model: launcherModel
  property bool shown: false
  readonly property string look: Settings.launcherLook === "palette" ? "palette" : "fzf"
  signal dismissed()
  signal firstFrame()
  property bool framed: true
  property real keyAt: 0
  function show(mode: string): void {
    framed = false;
    launcherModel.begin(mode);
    view.item?.input.forceActiveFocus();
  }

  // Keyboard handoff, one step per committed frame. Closed: None, so the invisible surface holds no
  // keyboard. Hyprland ignores None → Exclusive on a mapped surface, and takes None → OnDemand → Exclusive
  // only if each lands in its own commit; the click-outside grab is armed last, because Hyprland clears a
  // grab that is live while focus moves.
  // step: 1 OnDemand committed?, 2 Exclusive committed?, 3 settled (and while closed)
  property int step: 3
  property bool settled: step === 3 && shown
  property int kb: WlrKeyboardFocus.Exclusive
  property bool nudge: false  // flipped to force one more frame (and commit)
  onShownChanged: {
    if (shown) { kb = WlrKeyboardFocus.OnDemand; step = 1; }
    else { step = 3; kb = WlrKeyboardFocus.None; launcherModel.end(); }
  }
  Connections {
    target: root.contentItem.Window.window
    function onFrameSwapped() {
      if (root.keyAt) { root.model.perfLog.push({ k: "frame", ms: Date.now() - root.keyAt }); root.keyAt = 0; }
      if (!root.framed) { root.framed = true; root.firstFrame(); }
      if (root.step === 1) { root.kb = WlrKeyboardFocus.Exclusive; root.step = 2; root.nudge = !root.nudge; }
      else if (root.step === 2) root.step = 3;
    }
  }
  function scroll(notches: int): void { view.item?.wheel.notch(-120 * notches); }
  function listY(): int { return Math.round(view.item?.list.contentY ?? 0); }
  function previewFits(): bool { return view.item?.preview?.fits() ?? true; }

  screen: Wm.focusedScreen
  anchors.top: true
  margins.top: Math.round((screen?.height ?? 1440) * 0.2) // qmllint disable redundant-optional-chaining
  implicitWidth: view.item?.implicitWidth ?? 1
  implicitHeight: view.item?.implicitHeight ?? 1
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "monoline-launcher"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: kb  // see the handoff above
  mask: shown ? null : noInput
  Region { id: noInput }

  function close(): void { root.dismissed(); }
  function activate(): void { if (launcherModel.activate()) root.close(); }

  // An action's shortcut ("^x", "^⇧x", "⇧↵") runs it from the list, without opening ^l.
  function combo(e): string {
    const shift = (e.modifiers & Qt.ShiftModifier) ? "⇧" : "";
    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) return shift + "↵";
    if (!(e.modifiers & Qt.ControlModifier) || e.key < Qt.Key_A || e.key > Qt.Key_Z) return "";
    return "^" + shift + String.fromCharCode(e.key).toLowerCase();
  }
  function runShortcut(e): bool {
    const c = root.combo(e);
    const a = c ? launcherModel.actions.find(x => x.key === c) : null;
    if (!a) return false;
    a.run();
    if (!a.keep) root.close();
    else launcherModel.kept();
    return true;
  }

  // atEnd: the query's cursor is at its end, so → has nothing to move past.
  function handleKey(e, atEnd: bool): void {
    root.keyAt = Date.now();
    const ctrl = e.modifiers & Qt.ControlModifier;
    const plain = !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.ShiftModifier));
    // A ^⇧ combo is an action's shortcut (^⇧k moves a bar segment), never the ^k / ^j navigation.
    if (ctrl && (e.modifiers & Qt.ShiftModifier) && root.runShortcut(e)) { e.accepted = true; return; }
    // Esc steps out: the actions list, then a menu level, then the launcher.
    if (e.key === Qt.Key_Escape) { if (launcherModel.actionsOpen) launcherModel.actionsOpen = false; else if (!launcherModel.back()) root.close(); }
    // Backspace on an empty query goes up a menu level too.
    else if (e.key === Qt.Key_Backspace && launcherModel.query === "" && !launcherModel.actionsOpen && launcherModel.back()) {}
    // → opens the selected level (at the end of a query too); ← on an empty query closes the actions
    // list or goes back. Otherwise they move the cursor.
    else if (plain && e.key === Qt.Key_Right && atEnd && !launcherModel.actionsOpen && launcherModel.current?.level) root.activate();
    else if (plain && e.key === Qt.Key_Left && launcherModel.query === "" && (launcherModel.actionsOpen || launcherModel.path.length)) {
      if (launcherModel.actionsOpen) launcherModel.actionsOpen = false; else launcherModel.back();
    }
    else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !(e.modifiers & Qt.ShiftModifier)) root.activate();
    // Vim-ish: ^j/^k move, ^l opens the actions, ^h goes back (emacs ^n/^p move too).
    else if (e.key === Qt.Key_Down || (ctrl && (e.key === Qt.Key_N || e.key === Qt.Key_J))) launcherModel.move(1);
    else if (e.key === Qt.Key_Up || (ctrl && (e.key === Qt.Key_P || e.key === Qt.Key_K))) launcherModel.move(-1);
    else if (e.key === Qt.Key_PageDown) launcherModel.move(8);
    else if (e.key === Qt.Key_PageUp) launcherModel.move(-8);
    else if (e.key === Qt.Key_Tab) launcherModel.cycleMode(1);
    else if (e.key === Qt.Key_Backtab) launcherModel.cycleMode(-1);
    else if (ctrl && e.key === Qt.Key_L) { if (!launcherModel.actionsOpen) launcherModel.toggleActions(); }
    else if (ctrl && e.key === Qt.Key_H) { if (launcherModel.actionsOpen) launcherModel.actionsOpen = false; else launcherModel.back(); }
    else if (ctrl && (e.key === Qt.Key_Slash || e.key === Qt.Key_Question)) { launcherModel.actionsOpen = false; launcherModel.toggleHelp(); }
    else if (!root.runShortcut(e)) return;
    e.accepted = true;
  }

  // Click outside closes. Hyprland sometimes drops a grab in the same instant it's armed, while the
  // keyboard focus is still landing: that one is armed again a frame later instead of closing.
  HyprlandFocusGrab {
    id: grab
    windows: [root]
    property real armedAt: 0
    property int retries: 0
    function arm(): void { armedAt = Date.now(); active = true; }
    onCleared: {
      if (root.shown && Date.now() - armedAt < 50 && retries < 5) { retries++; rearm.restart(); }
      else root.close();
    }
  }
  Timer { id: rearm; interval: 16; onTriggered: if (root.settled) grab.arm() }
  onSettledChanged: { if (settled) { grab.retries = 0; grab.arm(); } else grab.active = false; }

  Model { id: launcherModel }

  Rectangle { width: 1; height: 1; color: root.nudge ? "#01000000" : "#02000000" }  // see `nudge`
  Loader {
    id: view
    visible: root.shown
    sourceComponent: root.look === "palette" ? paletteView : fzfView
    onLoaded: item.input.forceActiveFocus()
  }
  Component { id: fzfView; FzfView { model: root.model; launcher: root } }
  Component { id: paletteView; PaletteView { model: root.model; launcher: root } }
}
