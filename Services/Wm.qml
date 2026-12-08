pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Hyprland helpers. Hyprland 0.57 takes Lua dispatches, so HyprlandWorkspace.activate() (legacy syntax) is not used.
Singleton {
  id: root

  readonly property int focusedId: Hyprland.focusedWorkspace?.id ?? 1
  readonly property var toplevel: Hyprland.activeToplevel
  readonly property string appId: toplevel?.wayland?.appId ?? toplevel?.lastIpcObject?.class ?? ""
  readonly property string title: toplevel?.title ?? ""

  // Ids to show: 1–5 always, plus any higher normal workspace that exists.
  readonly property var ids: {
    const ws = Hyprland.workspaces.values.filter(w => w.id > 0).map(w => w.id);
    const n = Math.max(5, ...ws);
    return Array.from({ length: n }, (_, i) => i + 1);
  }

  function workspace(id: int): var { return Hyprland.workspaces.values.find(w => w.id === id) ?? null; }
  function occupied(id: int): bool { return (root.workspace(id)?.toplevels?.values?.length ?? 0) > 0; }
  function focus(id: int): void { Hyprland.dispatch(`hl.dsp.focus({ workspace = ${id} })`); }
}
