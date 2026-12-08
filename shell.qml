//@ pragma UseQApplication
// Software Qt Quick: no GPU context per window. Saves ~50 MB per bar; the flat hairline look needs no shaders.
//@ pragma Env QT_QUICK_BACKEND=software
//@ pragma Env QSG_RENDER_LOOP=threaded
// Non-incremental JS GC: the incremental one (Qt 6.8+ default) let the heap grow to 50-110 MB while
// typing in the launcher and never returned it; full collections of a ~4 MB heap take milliseconds.
//@ pragma Env QV4_GC_TIMELIMIT=0
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.Theme
import qs.Services
import qs.Bar
import qs.Notifications
import qs.Osd
import qs.Launcher

ShellRoot {
  Variants {
    id: bars
    model: Quickshell.screens
    Bar {
      onOpenHistory: Notifs.historyOpen = !Notifs.historyOpen
      onOpenCommands: query => { launcherIpc.open(""); if (launcherWin.item) launcherWin.item.model.query = query; }
    }
  }

  Osd { id: osd }

  LazyLoader {
    id: launcherWin
    property string pendingMode: ""
    property real openedAt: 0  // test hook: when the last open was asked for
    property int openMs: -1    // and how long until its first frame
    property bool shown: false
    active: false
    function show(mode: string): void {
      pendingMode = mode;
      openedAt = Date.now();
      shown = true;
      if (item) item.show(mode); else active = true;
    }
    Launcher {
      shown: launcherWin.shown
      onDismissed: launcherWin.shown = false
      onFirstFrame: launcherWin.openMs = Date.now() - launcherWin.openedAt
      Component.onCompleted: show(launcherWin.pendingMode)
    }
  }

  // Keybinds without a process spawn (~20 ms each): Hyprland sends these straight here.
  //   hl.bind("SUPER + space", hl.dsp.global("hairline:launcher"))   and clipboard, emoji, history
  // Under scripts/try.sh the Super binds are added at runtime, and any Hyprland config reload drops them
  // (Super+Space then runs the config's old launcher): add them back.
  Connections {
    target: Hyprland
    enabled: Quickshell.env("HAIRLINE_TRIAL") === "1"
    function onRawEvent(event) {
      if (event.name === "configreloaded")
        Quickshell.execDetached(["sh", "-c", 'exec "$1" binds >/dev/null 2>&1', "sh", Qt.resolvedUrl("scripts/try.sh").toString().replace("file://", "")]);
    }
  }
  GlobalShortcut { appid: "hairline"; name: "launcher"; description: "Toggle the launcher"; onPressed: launcherIpc.toggle() }
  GlobalShortcut { appid: "hairline"; name: "clipboard"; description: "Clipboard history"; onPressed: launcherIpc.toggleMode("clip") }
  GlobalShortcut { appid: "hairline"; name: "emoji"; description: "Emoji picker"; onPressed: launcherIpc.toggleMode("emoji") }
  GlobalShortcut { appid: "hairline"; name: "history"; description: "Notification history"; onPressed: Notifs.historyOpen = !Notifs.historyOpen }

  IpcHandler {
    id: launcherIpc
    target: "launcher"
    function toggle(): void { if (launcherWin.shown) launcherWin.shown = false; else launcherWin.show(""); }
    function openMs(): int { return launcherWin.openMs; }
    // mode: "" (everything), "apps", "clip", "emoji", "calc"
    function open(mode: string): void {
      if (launcherWin.shown) launcherWin.item.model.mode = mode; else launcherWin.show(mode);
    }
    function close(): void { launcherWin.shown = false; }
    // A mode's own key: closes the launcher if it is open in that mode, else opens (or switches to) it.
    function toggleMode(mode: string): void {
      if (launcherWin.shown && launcherWin.item?.model.mode === mode) launcherWin.shown = false; else open(mode);
    }
    // Introspection for tests.
    function settled(): bool { return !!launcherWin.item?.settled; }
    function isOpen(): bool { return launcherWin.shown && !!launcherWin.item?.visible; }
    function query(): string { return launcherWin.item?.model.query ?? ""; }
    function results(): string { return (launcherWin.item?.model.items ?? []).map(i => i.title).join("\n"); }
    function selected(): int { return launcherWin.item?.model.selected ?? -1; }
    function scroll(notches: int): void { launcherWin.item?.scroll(notches); }
    function listY(): int { return launcherWin.item?.listY() ?? -1; }
    function actionsOpen(): bool { return launcherWin.item?.model.actionsOpen ?? false; }
    function previewFits(): bool { return launcherWin.item?.previewFits() ?? true; }
    function perf(): string { return JSON.stringify(launcherWin.item?.model.perfLog ?? []); }
    function perfReset(): void { if (launcherWin.item) launcherWin.item.model.perfLog = []; }
    function previewRows(): string { return JSON.stringify(launcherWin.item?.model.current?.preview?.rows ?? []); }
    function previewText(): string { return launcherWin.item?.model.current?.preview?.text ?? ""; }
    function previewImage(): string { return launcherWin.item?.model.current?.preview?.image ?? ""; }
    function actionTitles(): string { return (launcherWin.item?.model.current?.actions ?? []).map(a => a.title).join("\n"); }
    function actionTitle(): string { const m = launcherWin.item?.model; return m?.actions[m.actionSelected]?.title ?? ""; }
    function actionSelectedIndex(): int { return launcherWin.item?.model.actionSelected ?? -1; }
    function mode(): string { return launcherWin.item?.model.mode ?? ""; }
    function look(): string { return launcherWin.item?.look ?? ""; }
  }

  IpcHandler {
    target: "osd"
    function flash(kind: string): void { osd.show(kind === "mic" ? "mic" : "vol"); }
    function barStep(steps: int): void { Audio.barStep(steps); }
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
    function dnd(): bool { return Notifs.dnd; }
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
    function setBarOpacity(v: string): bool { return Settings.setBarOpacity(parseFloat(v)); }
    function getBarOpacity(): real { return Settings.barOpacity; }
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
    function segment(name: string): bool { return !!bars.instances[0]?.segments[name]; }
    function volText(): string { return bars.instances[0]?.vol.label ?? ""; }
    function titleText(): string { return bars.instances[0]?.title.titleText ?? ""; }
    function layout(): string {
      const b = bars.instances[0];
      return JSON.stringify({ titleRight: Math.round(b.title.x + b.title.width), rightLeft: Math.round(b.rightGroup.x),
                               titleTextWidth: Math.round(b.title.textWidth) });
    }
    function tray(): string { return JSON.stringify(bars.instances[0]?.tray.state() ?? {}); }
    function trayToggle(): void { bars.instances[0]?.tray.toggle(); }
    function calendarToggle(): void { bars.instances[0]?.clock.calendar.toggle(); }
    function calendar(): string {
      const c = bars.instances[0]?.clock.calendar;
      return JSON.stringify({ open: c?.open ?? false, visible: c?.visible ?? false, month: c?.month ?? -1, year: c?.year ?? -1 });
    }
    function calendarShift(n: int): void { bars.instances[0]?.clock.calendar.shift(n); }
    function sysToggle(): void { const s = bars.instances[0]?.sys; if (s) { s.pinned = !s.pinned; s.overview.open = s.pinned; } }
    function sys(): string { return JSON.stringify({ open: bars.instances[0]?.sys.overview.open ?? false, info: Sys.info, rows: bars.instances[0]?.sys.overview.rows.length ?? 0 }); }
  }
}
