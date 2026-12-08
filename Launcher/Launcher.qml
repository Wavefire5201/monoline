import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Services

// The launcher window, created on open and destroyed on close (shell.qml's LazyLoader), so it costs
// nothing while hidden. Sized to its look, not full-screen: a transparent full-screen surface would
// cost ~14 MB per buffer. A click elsewhere closes it.
PanelWindow {
  id: root
  property alias model: model
  readonly property string look: Settings.launcherLook === "palette" ? "palette" : "fzf"
  signal dismissed()
  function previewFits(): bool { return view.item?.preview?.fits() ?? true; }

  screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
  anchors.top: true
  margins.top: Math.round((screen?.height ?? 1440) * 0.2)
  implicitWidth: view.item?.implicitWidth ?? 1
  implicitHeight: view.item?.implicitHeight ?? 1
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "hairline-launcher"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

  function close(): void { root.dismissed(); }
  function activate(): void { if (model.activate()) root.close(); }

  function handleKey(e): void {
    const ctrl = e.modifiers & Qt.ControlModifier;
    if (e.key === Qt.Key_Escape) { if (model.actionsOpen) model.actionsOpen = false; else root.close(); }
    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) root.activate();
    else if (e.key === Qt.Key_Down || (ctrl && (e.key === Qt.Key_N || e.key === Qt.Key_J))) model.move(1);
    else if (e.key === Qt.Key_Up || (ctrl && e.key === Qt.Key_P)) model.move(-1);
    else if (e.key === Qt.Key_PageDown) model.move(8);
    else if (e.key === Qt.Key_PageUp) model.move(-8);
    else if (e.key === Qt.Key_Tab) model.cycleMode(1);
    else if (e.key === Qt.Key_Backtab) model.cycleMode(-1);
    else if (ctrl && e.key === Qt.Key_K) model.toggleActions();
    else return;
    e.accepted = true;
  }

  HyprlandFocusGrab {
    windows: [root]
    active: root.visible
    onCleared: root.close()
  }

  Model { id: model }

  Loader {
    id: view
    sourceComponent: root.look === "palette" ? palette : fzf
    onLoaded: item.input.forceActiveFocus()
  }
  Component { id: fzf; FzfView { model: root.model; launcher: root } }
  Component { id: palette; PaletteView { model: root.model; launcher: root } }
}
