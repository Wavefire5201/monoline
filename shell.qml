pragma ComponentBehavior: Bound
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
import qs.Auth
import qs.Pins

ShellRoot {
  Variants {
    id: bars
    model: Quickshell.screens
    Bar {
      onOpenHistory: Notifs.historyOpen = !Notifs.historyOpen
      onOpenMenu: path => launcherIpc.menu(path)
    }
  }

  Osd { id: osd }

  LazyLoader {
    id: launcherWin
    property string pendingMode: ""
    property string pendingQuery: ""  // for a search() that arrives before the launcher exists
    property var pendingPath: null    // and a menu() level
    property real openedAt: 0  // test hook: when the last open was asked for
    property int openMs: -1    // and how long until its first frame
    property bool shown: false
    active: false
    function show(mode: string): void {
      pendingMode = mode;
      openedAt = Date.now();
      Paste.target = Wm.toplevel?.address ?? "";
      shown = true;
      if (item) item.show(mode); else active = true;
    }
    Launcher {
      shown: launcherWin.shown
      onDismissed: launcherWin.shown = false
      onFirstFrame: launcherWin.openMs = Date.now() - launcherWin.openedAt
      Component.onCompleted: {
        show(launcherWin.pendingMode);
        if (launcherWin.pendingPath) model.enter(launcherWin.pendingPath);
        else if (launcherWin.pendingQuery) model.query = launcherWin.pendingQuery;
      }
    }
  }

  // Keybinds without a process spawn (~20 ms each): Hyprland sends these straight here.
  //   hl.bind("SUPER + space", hl.dsp.global("monoline:launcher"))   and clipboard, emoji, history
  GlobalShortcut { appid: "monoline"; name: "launcher"; description: "Toggle the launcher"; onPressed: launcherIpc.toggle() }
  GlobalShortcut { appid: "monoline"; name: "clipboard"; description: "Clipboard history"; onPressed: launcherIpc.toggleMode("clip") }
  GlobalShortcut { appid: "monoline"; name: "emoji"; description: "Emoji picker"; onPressed: launcherIpc.toggleMode("emoji") }
  GlobalShortcut { appid: "monoline"; name: "history"; description: "Notification history"; onPressed: Notifs.historyOpen = !Notifs.historyOpen }
  // The menu, and straight into its most used levels; each closes it again.
  GlobalShortcut { appid: "monoline"; name: "menu"; description: "The menu"; onPressed: launcherIpc.menu("") }
  GlobalShortcut { appid: "monoline"; name: "menu-style"; description: "The menu: style"; onPressed: launcherIpc.menu("style") }
  GlobalShortcut { appid: "monoline"; name: "menu-system"; description: "The menu: lock, suspend, reboot, shut down"; onPressed: launcherIpc.menu("system") }
  GlobalShortcut { appid: "monoline"; name: "menu-bluetooth"; description: "The menu: bluetooth"; onPressed: launcherIpc.menu("bluetooth") }
  GlobalShortcut { appid: "monoline"; name: "pin-region"; description: "Pin a screen region over the windows"; onPressed: Pins.region() }
  GlobalShortcut { appid: "monoline"; name: "menu-screenshots"; description: "The menu: screenshots"; onPressed: launcherIpc.menu("capture/screenshots") }
  GlobalShortcut { appid: "monoline"; name: "menu-brightness"; description: "The menu: brightness"; onPressed: launcherIpc.menu("brightness") }

  IpcHandler {
    id: launcherIpc
    target: "launcher"
    function toggle(): void { if (launcherWin.shown) launcherWin.shown = false; else launcherWin.show(""); }
    // mode: "" (everything), "apps", "clip", "emoji", "help"
    function open(mode: string): void {
      if (launcherWin.shown) launcherWin.item.model.mode = mode; else launcherWin.show(mode);
    }
    function close(): void { launcherWin.shown = false; }
    // Opens run mode with `text` typed in: `search settings`, `search power`, `search bluetooth`.
    function search(text: string): void {
      launcherWin.pendingPath = null;
      launcherWin.pendingQuery = text;
      open("");
      if (launcherWin.item) launcherWin.item.model.query = text;
    }
    // Opens the menu at a level: `menu ""` (the top), `menu system`, `menu style/font`. Asked again for
    // the level already showing, it closes (one key opens and closes it).
    function menu(path: string): void {
      const p = path.split("/").map(x => x.trim()).filter(Boolean);
      const m = launcherWin.item?.model;
      if (launcherWin.shown && m?.mode === "menu" && m.path.join("/") === p.join("/")) { launcherWin.shown = false; return; }
      launcherWin.pendingPath = p;
      if (!launcherWin.shown) launcherWin.show("menu");
      launcherWin.item?.model.enter(p);
    }
    // A mode's own key: closes the launcher if it is open in that mode, else opens (or switches to) it.
    function toggleMode(mode: string): void {
      if (launcherWin.shown && launcherWin.item?.model.mode === mode) launcherWin.shown = false; else open(mode);
    }
  }

  IpcHandler {
    target: "osd"
    function flash(kind: string): void { osd.show(kind === "mic" ? "mic" : kind === "bri" ? "bri" : "vol"); }
  }
  IpcHandler {
    target: "brightness"
    // Percent up or down (brightness keys: `step 5`, `step -5`), or to a percent; both show the OSD.
    function step(pct: int): void { Brightness.step(pct); }
    function set(pct: int): void { Brightness.set(pct); }
    function get(): int { return Math.round(Brightness.level * 100); }
    function available(): bool { return Brightness.available; }
    // "backlight", "ddc" or "".
    function backend(): string { return Brightness.backend; }
    // Read the level again (after changing it on the monitor itself).
    function refresh(): void { Brightness.refresh(); }
  }

  // By path, so a Quickshell built without PAM or polkit still loads the rest of the shell.
  LazyLoader { id: lockWin; active: Settings.lockScreen; source: Qt.resolvedUrl("Auth/Lock.qml") }
  Idle {}
  LazyLoader { id: polkitWin; active: Settings.polkitAgent; source: Qt.resolvedUrl("Auth/Polkit.qml") }
  IpcHandler {
    target: "lock"
    function lock(): void { Session.lock(); }
    function isLocked(): bool { return Session.locked; }
  }

  LazyLoader { id: toastsWin; active: Notifs.enabled; Toasts {} }

  // Images pinned over the screen.
  Variants { id: pinLayers; model: Quickshell.screens; PinLayer {} }
  IpcHandler {
    target: "pin"
    // Select a region (slurp) and pin it where it was.
    function region(): void { Pins.region(); }
    // Pin an image file, centred on the focused screen.
    function file(path: string): void { Pins.file(path); }
    function clear(): void { Pins.clear(); }
    function count(): int { return Pins.count; }
  }
  LazyLoader { id: historyWin; active: Notifs.enabled; History {} }

  IpcHandler {
    target: "notifications"
    function toggleHistory(): void { Notifs.historyOpen = !Notifs.historyOpen; }
    function clear(): void { Notifs.clear(); }
    function toggleDnd(): void { Notifs.dnd = !Notifs.dnd; }
    function dnd(): bool { return Notifs.dnd; }
    function count(): int { return Notifs.list.length; }
  }

  IpcHandler {
    target: "settings"
    function setFont(family: string): void { Settings.setFont(family); }
    function getFont(): string { return Settings.font; }
    // Per-segment option, e.g. `setSegmentOption sys gpu true` (see segmentDefaults in Settings).
    function setSegmentOption(seg: string, key: string, on: bool): bool { return Settings.setSegmentOption(seg, key, on); }
    function listFonts(): string { return Fonts.families().join("\n"); }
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
    // Drop the inhibitor without changing the setting; monoline kill calls it before quitting.
    function release(): void { for (const b of bars.instances) b.released = true; }
  }

  IpcHandler {
    target: "bar"
    function trayToggle(): void { bars.instances[0]?.tray.toggle(); }
    function calendarToggle(): void { bars.instances[0]?.clock.calendar.toggle(); }
    function sysToggle(): void { bars.instances[0]?.pin("sys"); }
    function aiToggle(): void { bars.instances[0]?.pin("ai"); }
  }

  // Introspection for tests (scripts/dev-nested.sh routes test calls here). It returns launcher
  // results, clipboard rows and window titles, so it only answers with MONOLINE_DEBUG=1.
  IpcHandler {
    target: "debug"
    enabled: Quickshell.env("MONOLINE_DEBUG") === "1"
    // Opens the polkit dialog on a stand-in request (tests/fixtures/FakeAuthFlow.qml).
    function polkitFake(): string {
      const p = polkitWin.item;
      if (!p) return "polkitAgent is off";
      const c = Qt.createComponent(Qt.resolvedUrl("tests/fixtures/FakeAuthFlow.qml"));
      p.fake = c.createObject(p);
      return p.fake ? "ok" : c.errorString();
    }
    function polkitState(): string {
      const p = polkitWin.item, f = p?.flow;
      return JSON.stringify({ registered: !!p?.registered, open: !!p?.dialog, tries: f?.tries ?? [], failed: !!f?.failed, done: !!f?.isCompleted, ok: !!f?.isSuccessful, cancelled: !!f?.isCancelled, typed: p?.dialog?.typed.length ?? 0 });
    }
    function lockState(): string {
      const l = lockWin.item;
      return JSON.stringify({ locked: Session.locked, secure: !!l?.secure, busy: !!l?.busy, failed: !!l?.failed, typed: l?.typed.length ?? 0 });
    }
    function openMs(): int { return launcherWin.openMs; }
    function settled(): bool { return !!launcherWin.item?.settled; }
    function isOpen(): bool { return launcherWin.shown && !!launcherWin.item?.visible; }
    function query(): string { return launcherWin.item?.model.query ?? ""; }
    function results(): string { return (launcherWin.item?.model.items ?? []).map(i => i.title).join("\n"); }
    function resultBadges(): string { return (launcherWin.item?.model.items ?? []).map(i => i.badge ?? "").join("\n"); }
    function menuPath(): string { return (launcherWin.item?.model.path ?? []).join("/"); }
    function resultIds(): string { return (launcherWin.item?.model.items ?? []).map(i => i.id).join("\n"); }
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
    function mode(): string { return launcherWin.item?.model.mode ?? ""; }
    function look(): string { return launcherWin.item?.look ?? ""; }
    function barStep(steps: int): void { Audio.barStep(steps); }
    function audio(): string { return JSON.stringify({ ready: Audio.ready, volume: Audio.volume, node: Audio.sink?.name ?? "", channels: Audio.sink?.audio?.volumes ?? [] }); }
    function osdVisible(): bool { return osd.visible; }
    function osdText(): string { return osd.text; }
    function toasts(): string { return JSON.stringify(toastsWin.item?.list() ?? []); }
    function toastsVisible(): bool { return !!toastsWin.item?.visible; }
    function invokeToast(key: string): bool { return toastsWin.item?.invoke(key) ?? false; }
    function historyOpen(): bool { return !!historyWin.item?.visible; }
    function mic(): string { return Privacy.mic.join("\n"); }
    function cam(): string { return Privacy.cam.join("\n"); }
    function screen(): string { return Privacy.screen.join("\n"); }
    function segments(): string { return JSON.stringify(bars.instances[0]?.segments ?? {}); }
    // Each pin's frame on screen: {pid, x, y, w, h, zoom, shown}.
    function pins(): string {
      return JSON.stringify(pinLayers.instances.reduce((all, l) => all.concat(l.frames), [])
        .map(f => ({ pid: f.pid, x: Math.round(f.x), y: Math.round(f.y), w: f.width, h: f.height, zoom: f.zoom, shown: f.visible && f.host.visible })));
    }
    // Workspaces with a window that wants attention.
    function urgent(): string { return Hyprland.workspaces.values.filter(w => w.urgent).map(w => w.id).join(" "); }
    function segment(name: string): bool { return !!bars.instances[0]?.segments[name]; }
    function volText(): string { return bars.instances[0]?.volume?.label ?? ""; }
    function titleText(): string { return bars.instances[0]?.title?.titleText ?? ""; }
    // Per bar: its screen, workspace ids, active one and title text.
    function perMonitor(): string {
      return JSON.stringify(bars.instances.map(b => ({ screen: b.screen?.name ?? "", ids: b.segs.workspaces?.ids ?? [],
                                                      active: b.segs.workspaces?.activeId ?? 0, title: b.title?.titleText ?? "" })));
    }
    function layout(): string {
      const b = bars.instances[0];
      return JSON.stringify({ titleRight: Math.round(b.centerGroup.x + b.title.parent.x + b.title.width), rightLeft: Math.round(b.rightGroup.x),
                               titleTextWidth: Math.round(b.title.textWidth) });
    }
    function tray(): string { return JSON.stringify(bars.instances[0]?.tray.snapshot() ?? {}); }
    function calendar(): string {
      const c = bars.instances[0]?.clock.calendar;
      return JSON.stringify({ open: c?.open ?? false, visible: c?.visible ?? false, month: c?.month ?? -1, year: c?.year ?? -1 });
    }
    function calendarShift(n: int): void { bars.instances[0]?.clock.calendar.shift(n); }
    function toastActions(): string { return toastsWin.item?.actions() ?? ""; }
    function history(): string { return JSON.stringify(historyWin.item?.state() ?? {}); }
    function popup(): string { return bars.instances[0]?.popup ?? ""; }
    function privacyFake(apps: string): void { Privacy.mic = apps ? apps.split(",") : []; }
    function privacy(): string {
      const s = bars.instances[0]?.privacy;
      return JSON.stringify({ open: s?.popup.open ?? false, text: s?.text ?? "", rows: s?.popup.rows ?? [] });
    }
    function inhibiting(): bool { return bars.instances[0]?.inhibiting ?? false; }
    function ai(): string { const p = bars.instances[0]?.ai?.popup; return JSON.stringify({ open: p?.open ?? false, rows: p?.rows ?? [] }); }
    function dropAt(name: string, x: int): string { const d = bars.instances[0]?.dropAt(name, x); return JSON.stringify(d ? { side: d.side, index: d.index } : null); }
    function dragTo(name: string, x: int): void { bars.instances[0]?.place(name, x); }
    function segX(name: string): int { const s = bars.instances[0]?.segs[name]; return s ? Math.round(s.mapToItem(null, s.width / 2, 0).x) : -1; }
    function sysText(): string { return bars.instances[0]?.sys?.text ?? ""; }
    function sys(): string { return JSON.stringify({ open: bars.instances[0]?.sys.overview.open ?? false, info: Sys.info, rows: bars.instances[0]?.sys.overview.rows.length ?? 0 }); }
  }
}
