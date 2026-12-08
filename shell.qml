//@ pragma UseQApplication
// Software Qt Quick: no GPU context per window. Saves ~50 MB per bar; the flat hairline look needs no shaders.
//@ pragma Env QT_QUICK_BACKEND=software
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Theme
import qs.Services
import qs.Bar
import qs.Notifications
import qs.Osd

ShellRoot {
  Variants {
    id: bars
    model: Quickshell.screens
    Bar { onOpenHistory: Notifs.historyOpen = !Notifs.historyOpen }
  }

  Osd { id: osd }

  IpcHandler {
    target: "osd"
    function flash(kind: string): void { osd.show(kind === "mic" ? "mic" : "vol"); }
    // Introspection for tests.
    function visible(): bool { return osd.visible; }
    function text(): string { return osd.text; }
  }

  LazyLoader { id: toastsWin; active: Notifs.enabled; Toasts {} }
  LazyLoader { id: historyWin; active: Notifs.enabled; History {} }

  IpcHandler {
    target: "notifications"
    function toggleHistory(): void { Notifs.historyOpen = !Notifs.historyOpen; }
    function clear(): void { Notifs.clear(); }
    function toggleDnd(): void { Notifs.dnd = !Notifs.dnd; }
    // Introspection for tests.
    function count(): int { return Notifs.list.length; }
    function toasts(): string { return JSON.stringify(toastsWin.item?.list() ?? []); }
    function toastsVisible(): bool { return !!toastsWin.item?.visible; }
    function invokeToast(key: string): bool { return toastsWin.item?.invoke(key) ?? false; }
    function historyOpen(): bool { return !!historyWin.item?.visible; }
  }

  IpcHandler {
    target: "settings"
    function setFont(id: string): void { Settings.setFont(id); }
    function getFont(): string { return Settings.font; }
    function cycleFont(): void { Settings.setFont(Fonts.next(Settings.font)); }
    function listFonts(): string { return Fonts.list.map(f => `${f.id}\t${f.name}\t${f.family}`).join("\n"); }
    function activeFamily(): string { return Theme.font; }
    function setLauncherLook(look: string): void { Settings.setLauncherLook(look); }
    function getLauncherLook(): string { return Settings.launcherLook; }
  }

  IpcHandler {
    target: "wm"
    function focus(id: int): void { Wm.focus(id); }
  }

  IpcHandler {
    target: "coffee"
    function toggle(): void { Settings.coffee = !Settings.coffee; }
    function get(): bool { return Settings.coffee; }
  }

  IpcHandler {
    target: "privacy"
    function mic(): string { return Privacy.mic.join("\n"); }
    function cam(): string { return Privacy.cam.join("\n"); }
    function screen(): string { return Privacy.screen.join("\n"); }
  }

  // Introspection for tests.
  IpcHandler {
    target: "bar"
    function segments(): string { return JSON.stringify(bars.instances[0]?.segments ?? {}); }
    function titleText(): string { return bars.instances[0]?.title.titleText ?? ""; }
    function layout(): string {
      const b = bars.instances[0];
      return JSON.stringify({ titleRight: Math.round(b.title.x + b.title.width), rightLeft: Math.round(b.rightGroup.x) });
    }
  }
}
