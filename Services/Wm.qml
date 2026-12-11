pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Hyprland helpers. Hyprland 0.57 takes Lua dispatches, so HyprlandWorkspace.activate() (legacy syntax) is not used.
Singleton {
  id: root

  readonly property int focusedId: Hyprland.focusedWorkspace?.id ?? 1
  // Where popups open: the focused monitor, or the first screen before Hyprland reports one.
  readonly property ShellScreen focusedScreen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
  // activeToplevel only follows focus events, so right after a (re)start fall back to the client
  // Hyprland lists as most recently focused, while it's on the focused workspace.
  readonly property var toplevel: Hyprland.activeToplevel
      ?? Hyprland.toplevels.values.find(t => t.lastIpcObject?.focusHistoryID === 0 && t.workspace && t.workspace === Hyprland.focusedWorkspace) ?? null
  readonly property string appId: toplevel?.wayland?.appId ?? toplevel?.lastIpcObject?.class ?? ""
  readonly property string title: toplevel?.title ?? ""

  // Ids to show: 1–5 always, plus any higher normal workspace that exists.
  readonly property var ids: {
    const ws = Hyprland.workspaces.values.filter(w => w.id > 0).map(w => w.id);
    const n = Math.max(5, ...ws);
    return Array.from({ length: n }, (_, i) => i + 1);
  }

  // With several monitors each bar shows its own monitor's workspaces and only its own window title.
  readonly property bool multi: Hyprland.monitors.values.length > 1
  function idsFor(monitor): var {
    if (!root.multi || !monitor) return root.ids;
    const own = Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor === monitor).map(w => w.id);
    const act = monitor.activeWorkspace?.id ?? 0;
    return [...new Set(own.concat(act > 0 ? [act] : []))].sort((a, b) => a - b);
  }
  function activeOn(monitor): int { return root.multi && monitor ? (monitor.activeWorkspace?.id ?? 0) : root.focusedId; }
  function titleOn(monitor): bool { return !root.multi || !monitor || root.toplevel?.workspace?.monitor === monitor; }
  function workspace(id: int): var { return Hyprland.workspaces.values.find(w => w.id === id) ?? null; }
  function occupied(id: int): bool { return (root.workspace(id)?.toplevels?.values?.length ?? 0) > 0; }
  // A window there asked for attention (a browser opening a tab, a terminal bell); cleared on focus.
  function urgent(id: int): bool { return !!root.workspace(id)?.urgent; }
  function focus(id: int): void { Hyprland.dispatch(`hl.dsp.focus({ workspace = ${id} })`); }
}
