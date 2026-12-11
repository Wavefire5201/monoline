import QtQuick
import Quickshell
import qs.Services
import qs.Theme
import "../Helpers/Fuzzy.js" as Fuzzy

// The menu: a tree of short lists, after Omarchy's. The top level is a handful of nouns (capture,
// style, toggle, bar, brightness, bluetooth, media, notifications, system); each opens a level, and the leaves
// act. The column on the right says where a row stands ("on", "left", "current", "›" for a level),
// and a list of choices opens on the current one. In the launcher's menu mode Esc or Backspace on
// an empty query goes back a level, and typing searches everything below the level you are on.
// In run mode the same rows turn up on a strong match ("coffee", "font size"); a level found there
// opens the menu at it.
Scope {
  id: root

  // Opens the menu at a path (Model switches to menu mode).
  signal openPath(var path)
  // Rows changed under the open level (the screenshots folder was read).
  signal updated()
  Connections { target: Shots; function onListChanged() { root.updated(); } }
  // The power row waiting for a second Enter ("reboot", "shutdown"); cleared when the query changes.
  property string armed: ""

  function sh(cmd: string): void { Quickshell.execDetached(["sh", "-c", cmd]); }
  function onOff(b: bool): string { return b ? "on" : "off"; }
  // A row that opens a level; value (the current font, say) shows beside the "›".
  function level(path: var, title: string, sub: string, value: string, aliases: var): var {
    return { key: "menu:" + path.join("/"), title, sub, menu: path, badge: value ? value + " ›" : "›", aliases: aliases ?? [] };
  }
  function toggle(key: string, title: string, sub: string, on: bool, set: var, aliases: var): var {
    return { key, title, sub, badge: root.onOff(on), toggle: true, keep: true, aliases: aliases ?? [], run: () => set(!on) };
  }
  // One of a list of choices (fonts, sizes, looks): the current one says so and is selected on open.
  function choice(key: string, title: string, sub: string, current: bool, run: var): var {
    return { key, title, sub, badge: current ? "current" : "", current, keep: true, run };
  }

  // The rows at a path ([] is the top level).
  function rows(path: var): var {
    const p = path.join("/");
    if (p.startsWith("bar/")) return root.segmentRows(path[1]);
    switch (p) {
    case "": return [
      root.level(["capture"], "capture", Tools.has("grim") ? "screenshot, pin a region, browse screenshots" : "browse screenshots", "", ["screenshot"]),
      root.level(["style"], "style", "font, font size, launcher look, bar opacity", "", ["settings", "appearance"]),
      root.level(["toggle"], "toggle", "coffee, do not disturb, clock" + (Bt.present ? ", bluetooth" : ""), ""),
      root.level(["bar"], "bar", "show, hide and move bar segments (or drag them on the bar)", ""),
      Brightness.available ? root.level(["brightness"], "brightness", Brightness.backend === "ddc" ? "the monitor, over DDC/CI" : "the backlight",
        Math.round(Brightness.level * 100) + "%", ["screen", "backlight", "monitor"]) : null,
      Bt.present ? root.level(["bluetooth"], "bluetooth", "power and paired devices", Bt.on ? "on" : "off") : null,
      Media.player ? root.level(["media"], "media", Media.player.identity || "player", "") : null,
      root.level(["notifications"], "notifications", "history, do not disturb, clear", String(Notifs.list.length)),
      root.level(["system"], "system", "lock, suspend, log out, reboot, shut down", "", ["power", "session"]),
    ].filter(Boolean);

    case "capture": {
      // heavy: run mode doesn't list every screenshot.
      const browse = Object.assign(root.level(["capture", "screenshots"], "screenshots", "browse, copy, pin, edit, delete", "", ["browse", "shots"]), { heavy: true });
      if (!Tools.has("grim")) return [browse];
      // The launcher closes first, so it isn't in the picture.
      const shot = (key, title, grab, to) => ({ key: "shot:" + key, title, sub: to, aliases: ["screenshot " + title], run: () => root.sh(`sleep 0.3; ${grab} | ${to}`) });
      const file = `${Tools.pictures}/Screenshots/$(date +%Y-%m-%d_%H-%M-%S).png`;
      const save = `{ mkdir -p "${Tools.pictures}/Screenshots"; f="${file}"; cat > "$f"; wl-copy < "$f"; }`;
      const region = 'g=$(slurp) || exit; grim -g "$g" -';
      const out = [];
      if (Tools.has("slurp")) out.push(shot("region", "region → clipboard", region, "wl-copy"), shot("region-file", "region → file", region, save));
      out.push(shot("screen", "screen → clipboard", "grim -", "wl-copy"), shot("screen-file", "screen → file", "grim -", save));
      if (Tools.has("slurp") && Tools.has("satty")) out.push(shot("region-edit", "region → edit", region, "satty -f -"));
      if (Tools.has("slurp")) out.push({ key: "shot:region-pin", title: "region → pin", sub: "keep it on screen, over the windows",
                                         aliases: ["pin", "screenshot pin"], run: () => Pins.region() });
      return out.concat([browse]);
    }
    case "capture/screenshots": return root.shotRows();

    case "style": return [
      // heavy: run-mode search doesn't go into the font list (hundreds of names that would bury apps).
      Object.assign(root.level(["style", "font"], "font", "the shell's typeface", Fonts.resolve(Settings.font)), { heavy: true }),
      root.level(["style", "font size"], "font size", "text size everywhere", `${Settings.fontSize} px`),
      root.level(["style", "look"], "launcher look", "fzf list or centred palette", Settings.launcherLook, ["look"]),
      root.level(["style", "bar opacity"], "bar opacity", "how see-through the bar is", `${Math.round(Settings.barOpacity * 100)}%`),
    ];
    case "style/font": return Fonts.families().map(f => root.choice("font:" + f, f,
      f === Fonts.bundled ? "bundled" : Fonts.isMono(f) ? "monospace" : "", Fonts.resolve(Settings.font) === f, () => Settings.setFont(f)));
    case "style/font size": return [12, 13, 14, 15, 16, 17, 18, 20].map(px => root.choice("size:" + px, `${px} px`, "",
      Settings.fontSize === px, () => Settings.setFontSize(px)));
    case "style/look": return ["fzf", "palette"].map(look => root.choice("look:" + look, look,
      look === "fzf" ? "list and preview" : "centred box", Settings.launcherLook === look, () => Settings.setLauncherLook(look)));
    case "style/bar opacity": return [100, 90, 85, 75, 60].map(pct => Object.assign(root.choice("opacity:" + pct, `${pct}%`, "",
      Math.round(Settings.barOpacity * 100) === pct, () => Settings.setBarOpacity(pct / 100)), { aliases: ["transparency"] }));

    case "toggle": return [
      root.toggle("coffee", "coffee", "keep the screen awake", Settings.coffee, v => Settings.coffee = v, ["caffeine", "idle inhibit"]),
      root.toggle("dnd", "do not disturb", "hold notification popups", Notifs.dnd, v => Notifs.dnd = v, ["dnd", "notifications"]),
      root.toggle("clock24", "24-hour clock", Settings.clock24 ? "19:52" : "7:52pm", Settings.clock24, v => Settings.clock24 = v, ["clock"]),
      Bt.present ? root.toggle("bt:power", "bluetooth", "the adapter", Bt.on, v => Bt.setOn(v), ["bt"]) : null,
    ].filter(Boolean);

    case "bar": return Settings.segmentNames.map(n => {
      const side = Settings.segmentSide(n);
      return Object.assign(root.level(["bar", n], n, side ? `shown on the ${side}` : "hidden", side || "hidden"), {
        key: "seg:" + n,
        // ^⇧k / ^⇧j move it without opening it; ^l lists the rest.
        actions: root.segmentRows(n).map(r => ({ title: r.toggle ? `${r.title}: ${r.badge}` : r.title, key: r.shortcut, keep: true, run: r.run })),
      });
    });

    case "brightness": {
      if (!Brightness.available) return [];
      const now = Math.round(Brightness.level * 100);
      return [
        { key: "bri:up", title: "brighter", sub: "10% up (or scroll on the bar)", badge: now + "%", keep: true, run: () => Brightness.move(10, true) },
        { key: "bri:down", title: "dimmer", sub: "10% down", keep: true, aliases: ["darker"], run: () => Brightness.move(-10, true) },
      ].concat((Brightness.backend === "ddc" ? [100, 75, 50, 25, 10, 0] : [100, 75, 50, 25, 10, 1]).map(pct =>
        root.choice("bri:" + pct, pct + "%", "", now === pct, () => Brightness.move(pct, false))));
    }

    case "bluetooth": {
      if (!Bt.present) return [];
      const out = [root.toggle("bt:power", "power", "the adapter", Bt.on, v => Bt.setOn(v), ["bluetooth", "bt"])];
      for (const d of Bt.paired) {
        const name = (d.name || d.address).toLowerCase();
        out.push(d.connected
          ? { key: "bt:off:" + d.address, title: name, sub: (d.batteryAvailable ? `battery ${Math.round(d.battery * 100)}% · ` : "") + "enter disconnects",
              badge: "connected", keep: true, aliases: ["bt " + name], run: () => d.disconnect() }
          : { key: "bt:on:" + d.address, title: name, sub: Bt.on ? "enter connects" : "enter turns bluetooth on and connects",
              badge: "paired", keep: true, aliases: ["bt " + name], run: () => Bt.connect(d) });
      }
      return out;
    }

    case "media": {
      const pl = Media.player;
      if (!pl) return [];
      const who = pl.identity || "player";
      return [
        { key: "media:toggle", title: pl.isPlaying ? "pause" : "play", sub: `${who}: ${pl.trackTitle || "nothing"}`, aliases: ["media", "play", "pause"], keep: true, run: () => pl.togglePlaying() },
        pl.canGoNext ? { key: "media:next", title: "next", sub: who, aliases: ["skip"], keep: true, run: () => pl.next() } : null,
        pl.canGoPrevious ? { key: "media:prev", title: "previous", sub: who, keep: true, run: () => pl.previous() } : null,
      ].filter(Boolean);
    }

    case "notifications": return [
      { key: "notif:history", title: "show history", sub: "super n", run: () => Notifs.historyOpen = true },
      root.toggle("dnd", "do not disturb", "hold notification popups", Notifs.dnd, v => Notifs.dnd = v, ["dnd"]),
      { key: "notif:clear", title: "clear", sub: "dismiss them all", badge: String(Notifs.list.length), keep: true, run: () => Notifs.clear() },
    ];

    case "system": {
      const lock = Tools.has("hyprlock") ? "hyprlock" : "loginctl lock-session";
      // The two that end the session ask for a second Enter; the dangerous ones sit last.
      const confirm = (key, title, cmd) => root.armed === key
        ? { key: "power:" + key, title, sub: cmd, badge: "enter again", run: () => root.sh(cmd) }
        : { key: "power:" + key, title, sub: cmd, keep: true, run: () => root.armed = key };
      return [
        { key: "power:lock", title: "lock", sub: Settings.lockScreen ? "monoline" : lock, run: () => Session.lock() },
        { key: "power:suspend", title: "suspend", sub: "systemctl suspend", aliases: ["sleep"], run: () => root.sh("systemctl suspend") },
        { key: "power:logout", title: "log out", sub: "leave Hyprland", aliases: ["exit"], run: () => root.sh("hyprctl dispatch 'hl.dsp.exit()'") },
        confirm("reboot", "reboot", "systemctl reboot"),
        confirm("shutdown", "shut down", "systemctl poweroff"),
      ];
    }
    }
    return [];
  }

  // One row per screenshot, newest first: ↵ copies it, ^l for the rest. Reading the folder again
  // (Shots.refresh) redraws the level through updated().
  function shotRows(): var {
    Shots.refresh(false);
    const viewer = Tools.has("imv") ? "imv" : "xdg-open";
    const size = n => n >= 1048576 ? (n / 1048576).toFixed(1) + " MB" : Math.max(1, Math.round(n / 1024)) + " KB";
    const run = (cmd, path) => Quickshell.execDetached(["sh", "-c", cmd, "sh", path]);
    return Shots.list.map(s => {
      // A name that is only a timestamp says nothing the date doesn't.
      const stamp = /^\d{4}-\d\d-\d\d[_ T-]?[\d-]*\.\w+$/.test(s.name);
      const when = Qt.formatDateTime(new Date(s.time * 1000), "MMM d, hh:mm:ss").toLowerCase() + (stamp ? "" : "  " + s.name);
      const dims = s.w ? `${s.w}×${s.h}` : "";
      const sub = [dims, size(s.size)].filter(Boolean).join(" · ");
      const url = "file://" + s.path;
      const acts = [
        { title: "copy", key: "↵", run: () => run('wl-copy --type "$(file -b --mime-type -- "$1")" < "$1"', s.path) },
        { title: "pin on screen", key: "^t", run: () => Pins.file(s.path) },
        { title: `open in ${viewer}`, key: "^o", run: () => run(viewer + ' "$1"', s.path) },
        Tools.has("satty") ? { title: "edit in satty", key: "^e", run: () => run('satty -f "$1"', s.path) } : null,
        { title: "copy the path", key: "^y", run: () => run('printf %s "$1" | wl-copy', s.path) },
        { title: "show in the file manager", key: "^f", run: () => run('dbus-send --session --dest=org.freedesktop.FileManager1 --type=method_call /org/freedesktop/FileManager1 org.freedesktop.FileManager1.ShowItems array:string:"file://$1" string:"" || xdg-open "$(dirname "$1")"', s.path) },
        { title: "delete (to the trash)", key: "^x", keep: true, run: () => Shots.remove(s.path) },
      ].filter(Boolean);
      return { key: "shot-file:" + s.name, title: when, sub, badge: dims, aliases: [s.name], image: url, run: acts[0].run, actions: acts,
               preview: { kind: "image", title: when, sub, image: url, imageW: s.w, imageH: s.h,
                          rows: [["file", s.name], ["size", sub]] } };
    });
  }

  // One segment's level: show or hide, move, change group, and its options.
  function segmentRows(n: string): var {
    if (!Settings.segmentNames.includes(n)) return [];
    const side = Settings.segmentSide(n), home = Settings.defaultSide(n);
    const out = [{ key: `seg:${n}:show`, title: side ? "hide" : "show", sub: side ? `on the ${side} now` : "hidden now",
                   badge: side || "hidden", keep: true, run: () => Settings.setSegment(n, !side, home) }];
    if (side) {
      out.push({ key: `seg:${n}:earlier`, title: "move earlier", sub: "or drag it on the bar", shortcut: "^⇧k", badge: "^⇧k", keep: true, run: () => Settings.moveSegment(n, -1) },
               { key: `seg:${n}:later`, title: "move later", sub: "or drag it on the bar", shortcut: "^⇧j", badge: "^⇧j", keep: true, run: () => Settings.moveSegment(n, 1) });
      for (const s of ["left", "center", "right"].filter(s => s !== side))
        out.push({ key: `seg:${n}:to:${s}`, title: `to the ${s}`, sub: "the end of that group", keep: true, run: () => Settings.setSegment(n, true, s) });
    }
    for (const k of Object.keys(Settings.segmentDefaults[n] ?? {})) {
      const v = Settings.segmentOption(n, k);
      out.push(root.toggle(`seg:${n}:opt:${k}`, k.replace(/([A-Z])/g, " $1").toLowerCase(), "show it in the segment", v, x => Settings.setSegmentOption(n, k, x)));
    }
    return out;
  }

  // Every row at and below a path, each once (by key), with where it lives and the names that place
  // goes by ("system", "power"): [{c, where, places}]. light: skip heavy levels.
  function flatten(path: var, light: bool): var {
    const out = [], seen = new Set();
    const walk = (at, places, depth) => {
      for (const c of root.rows(at)) {
        if (seen.has(c.key)) continue;
        seen.add(c.key);
        out.push({ c, where: at, places });
        if (c.menu && depth < 3 && !(light && c.heavy)) {
          const names = [c.title, ...(c.aliases ?? [])];
          // The level's own names, and each place above followed by them ("look", "style look").
          walk(c.menu, names.concat(places.reduce((all, p) => all.concat(names.map(n => p + " " + n)), [])), depth + 1);
        }
      }
    };
    walk(path, [], 0);
    return out;
  }

  function item(c, where: var): var {
    const open = c.menu ? () => root.openPath(c.menu) : null;
    const run = open ?? c.run;
    const keep = c.menu ? true : !!c.keep;
    // From a search, a row from deeper down says where it lives.
    const sub = where?.length ? `${where.join(" › ")} · ${c.sub ?? ""}`.replace(/ · $/, "") : (c.sub ?? "");
    const acts = (c.actions ?? [{ title: c.menu ? "open" : "run", keep, run }]).map((a, i) => Object.assign({ id: `cmd:${c.key}:${i}` }, a));
    return { id: "cmd:" + c.key, section: "commands", kind: "cmd", icon: "", glyph: c.menu ? "›" : c.image ? "▣" : "·", image: c.image ?? "",
             title: c.title, sub, badge: c.badge ?? "", current: !!c.current, level: !!c.menu, preview: c.preview ?? { title: c.title, sub, text: "" },
             keep, run, actions: acts };
  }
  function score(ql: string, c, where: var): real {
    const place = where.join(" ");
    return Math.max(...[c.title, place ? place + " " + c.title : "", ...(c.aliases ?? [])].filter(Boolean)
      .map(f => Fuzzy.score(ql, f.toLowerCase(), true) ?? -1));
  }
  // Starts a row's title, an alias, or "level title" ("font size", "system reboot", "power reboot").
  function starts(ql: string, x): bool {
    return [x.c.title, ...(x.c.aliases ?? []), ...x.places.map(p => p + " " + x.c.title)].some(f => f.toLowerCase().startsWith(ql));
  }

  // Menu mode: the level's rows in order, or with a query everything below it, best first.
  function menuQuery(path: var, q: string, limit: int): var {
    const ql = q.trim().toLowerCase();
    if (!ql) return root.rows(path).map(c => root.item(c, null));
    return root.flatten(path, false).map((x, i) => ({ x, i, s: root.score(ql, x.c, x.where.slice(path.length)) })).filter(y => y.s >= 0)
      .sort((a, b) => b.s - a.s || a.i - b.i).slice(0, limit).map(y => root.item(y.x.c, y.x.where.slice(path.length)));
  }

  // Run mode: rows from the whole tree, but only when the query starts one (three letters or more), so
  // an app search like "fi" or "fil" never sinks under "region → file". Shallower rows first.
  function query(q: string, limit: int): var {
    const ql = q.trim().toLowerCase();
    if (ql.length < 3) return [];
    const out = [];
    // A title match beats a match through its level; shallower first, then menu order.
    root.flatten([], true).forEach((x, i) => {
      if (root.starts(ql, x)) out.push({ x, i, s: (x.c.title.toLowerCase().startsWith(ql) ? 10 : 0) - x.where.length });
    });
    out.sort((a, b) => b.s - a.s || a.i - b.i);  // (sort isn't stable here)
    return out.slice(0, limit).map(({ x }) => root.item(x.c, x.where));
  }
}
