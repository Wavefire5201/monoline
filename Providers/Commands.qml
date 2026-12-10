import QtQuick
import Quickshell
import qs.Services
import qs.Theme
import "../Helpers/Fuzzy.js" as Fuzzy

// Shell commands in run mode. A query whose first word names a menu ("settings", "font", "look",
// "bar", "power", "screenshot", "font size", "bar opacity") lists that menu, filtered by the rest; a
// row ending in "›" opens its menu by typing the prefix. Other commands show only on a strong match
// (prefix, word start, substring) or a multi-word query, so a two-letter app search like "fi" isn't
// buried under them.
Scope {
  id: root

  // Types a menu prefix into the launcher (Model sets its query).
  signal openMenu(string prefix)
  // The power row waiting for a second Enter ("reboot", "shutdown"); cleared when the query changes.
  property string armed: ""

  readonly property var menuNames: ["font size", "bar opacity", "settings", "font", "look", "bar", "power", "screenshot"]
  function sub(name: string, sub: string): var {
    return { key: "menu:" + name, title: name + " ›", sub, keep: true, run: () => root.openMenu(name + " ") };
  }
  function sh(cmd: string): void { Quickshell.execDetached(["sh", "-c", cmd]); }

  function menu(name: string): var {
    switch (name) {
    case "settings": return [
      root.sub("font", Settings.font),
      root.sub("font size", `${Settings.fontSize} px`),
      root.sub("look", Settings.launcherLook),
      root.sub("bar", "segments: show, hide, move"),
      root.sub("bar opacity", `${Math.round(Settings.barOpacity * 100)}%`),
      { key: "clock", title: `clock: ${Settings.clock24 ? "24-hour" : "12-hour"}`, sub: `switch to ${Settings.clock24 ? "12" : "24"}-hour`,
        keep: true, run: () => Settings.clock24 = !Settings.clock24 },
      { key: "coffee", title: `coffee: ${Settings.coffee ? "on" : "off"}`, sub: "keep the screen awake", aliases: ["caffeine", "idle inhibit"],
        keep: true, run: () => Settings.coffee = !Settings.coffee },
      { key: "dnd", title: `do not disturb: ${Notifs.dnd ? "on" : "off"}`, sub: "hold notification popups", aliases: ["notifications"],
        keep: true, run: () => Notifs.dnd = !Notifs.dnd },
    ];
    case "font": return Fonts.families().map(f => ({
      key: "font:" + f, title: f, sub: [f === Fonts.bundled ? "bundled" : Fonts.isMono(f) ? "monospace" : "", Fonts.resolve(Settings.font) === f ? "current" : ""].filter(Boolean).join(" · "),
      keep: true, run: () => Settings.setFont(f) }));
    case "font size": return [12, 13, 14, 15, 16, 17, 18, 20].map(px => ({
      key: "size:" + px, title: `${px} px`, sub: Settings.fontSize === px ? "current" : "", keep: true, run: () => Settings.setFontSize(px) }));
    case "look": return ["fzf", "palette"].map(look => ({
      key: "look:" + look, title: look, sub: Settings.launcherLook === look ? "current" : look === "fzf" ? "list and preview" : "centred box",
      keep: true, run: () => Settings.setLauncherLook(look) }));
    case "bar opacity": return [100, 90, 85, 75, 60].map(pct => ({
      key: "opacity:" + pct, title: `${pct}%`, sub: Math.round(Settings.barOpacity * 100) === pct ? "current" : "", aliases: ["transparency"],
      keep: true, run: () => Settings.setBarOpacity(pct / 100) }));
    case "bar": return Settings.segmentNames.map(n => {
      const side = Settings.segmentSide(n), home = Settings.defaultSide(n);
      return { key: "seg:" + n, title: n, sub: side ? `shown · ${side}` : "hidden", keep: true,
               run: () => Settings.setSegment(n, !side, home),
               actions: [
                 { title: side ? "hide" : "show", key: "↵", keep: true, run: () => Settings.setSegment(n, !side, home) },
                 { title: "move earlier", key: "^⇧k", keep: true, run: () => Settings.moveSegment(n, -1) },
                 { title: "move later", key: "^⇧j", keep: true, run: () => Settings.moveSegment(n, 1) },
                 ...["left", "center", "right"].filter(s => s !== side).map(s => ({ title: `to ${s}`, keep: true, run: () => Settings.setSegment(n, true, s) })),
                 // Its options ("cpu graph: on"); Enter flips one.
                 ...Object.keys(Settings.segmentDefaults[n] ?? {}).map(k => {
                   const v = Settings.segmentOption(n, k);
                   return { title: `${k.replace(/([A-Z])/g, " $1").toLowerCase()}: ${v ? "on" : "off"}`, keep: true,
                            run: () => Settings.setSegmentOption(n, k, !v) };
                 }),
               ] };
    });
    case "power": {
      const lock = Tools.has("hyprlock") ? "hyprlock" : "loginctl lock-session";
      const confirm = (key, title, cmd) => root.armed === key
        ? { key: "power:" + key, title: `${title}: enter again to confirm`, sub: cmd, run: () => root.sh(cmd) }
        : { key: "power:" + key, title, sub: cmd, keep: true, run: () => root.armed = key };
      return [
        { key: "power:lock", title: "lock", sub: Settings.lockScreen ? "monoline" : lock, run: () => Session.lock() },
        { key: "power:suspend", title: "suspend", sub: "systemctl suspend", aliases: ["sleep"], run: () => root.sh("systemctl suspend") },
        { key: "power:logout", title: "log out", sub: "leave Hyprland", aliases: ["exit"], run: () => root.sh("hyprctl dispatch 'hl.dsp.exit()'") },
        confirm("reboot", "reboot", "systemctl reboot"),
        confirm("shutdown", "shut down", "systemctl poweroff"),
      ];
    }
    case "screenshot": {
      if (!Tools.has("grim")) return [];
      // The launcher closes first, so it isn't in the picture.
      const shot = (key, title, grab, to) => ({ key: "shot:" + key, title, sub: to, run: () => root.sh(`sleep 0.3; ${grab} | ${to}`) });
      const file = `${Tools.pictures}/Screenshots/$(date +%Y-%m-%d_%H-%M-%S).png`;
      const save = `{ mkdir -p "${Tools.pictures}/Screenshots"; f="${file}"; cat > "$f"; wl-copy < "$f"; }`;
      const region = 'g=$(slurp) || exit; grim -g "$g" -';
      const rows = [];
      if (Tools.has("slurp")) rows.push(shot("region", "region → clipboard", region, "wl-copy"), shot("region-file", "region → file", region, save));
      rows.push(shot("screen", "screen → clipboard", "grim -", "wl-copy"), shot("screen-file", "screen → file", "grim -", save));
      if (Tools.has("slurp") && Tools.has("satty")) rows.push(shot("region-edit", "region → edit", region, "satty -f -"));
      return rows;
    }
    }
    return [];
  }

  function commands(): var {
    const c = [
      root.sub("settings", "font, look, bar, clock…"),
      root.sub("font", Settings.font),
      root.sub("look", Settings.launcherLook),
      root.sub("bar", "segments"),
      root.sub("power", "lock, suspend, log out, reboot, shut down"),
    ];
    if (Tools.has("grim")) c.push(root.sub("screenshot", "region or screen"));
    c.push({ key: "coffee", title: `coffee: turn ${Settings.coffee ? "off" : "on"}`, sub: "keep the screen awake", aliases: ["caffeine", "idle inhibit"],
             run: () => Settings.coffee = !Settings.coffee });
    const p = Media.player;
    if (p) {
      const who = p.identity || "player";
      c.push({ key: "media:toggle", title: "media: play/pause", sub: `${who}: ${p.trackTitle || "nothing"}`, aliases: ["pause", "play"], run: () => p.togglePlaying() });
      if (p.canGoNext) c.push({ key: "media:next", title: "media: next", sub: who, aliases: ["skip"], run: () => p.next() });
      if (p.canGoPrevious) c.push({ key: "media:prev", title: "media: previous", sub: who, run: () => p.previous() });
    }
    if (Bt.present) {
      c.push({ key: "bt:power", title: `bluetooth: turn ${Bt.on ? "off" : "on"}`, sub: `now ${Bt.on ? "on" : "off"}`,
               aliases: ["bt"], run: () => Bt.setOn(!Bt.on) });
      for (const d of Bt.paired) {
        const name = (d.name || d.address).toLowerCase();
        c.push(d.connected
          ? { key: "bt:off:" + d.address, title: `bluetooth: disconnect ${name}`, sub: d.batteryAvailable ? `battery ${Math.round(d.battery * 100)}%` : "connected",
              aliases: ["bt " + name], run: () => d.disconnect() }
          : { key: "bt:on:" + d.address, title: `bluetooth: connect ${name}`, sub: Bt.on ? "paired" : "paired · turns bluetooth on",
              aliases: ["bt " + name], run: () => Bt.connect(d) });
      }
    }
    c.push({ key: "notif:dnd", title: `notifications: do not disturb ${Notifs.dnd ? "off" : "on"}`, sub: `now ${Notifs.dnd ? "on" : "off"}`,
             aliases: ["dnd"], run: () => Notifs.dnd = !Notifs.dnd });
    c.push({ key: "notif:clear", title: "notifications: clear", sub: `${Notifs.list.length} in history`, run: () => Notifs.clear() });
    return c;
  }

  function item(c): var {
    const acts = (c.actions ?? [{ title: c.keep && c.title.endsWith("›") ? "open" : "run", keep: c.keep, run: c.run }])
      .map((a, i) => Object.assign({ id: `cmd:${c.key}:${i}` }, a));
    return { id: "cmd:" + c.key, section: "commands", kind: "cmd", icon: "", glyph: "›", image: "",
             title: c.title, sub: c.sub, preview: { title: c.title, sub: c.sub, text: "" },
             keep: !!c.keep, run: c.run, actions: acts };
  }
  function score(ql: string, c): real {
    return Math.max(...[c.title, ...(c.aliases ?? [])].map(f => Fuzzy.score(ql, f.toLowerCase(), true) ?? -1));
  }

  // The menu a query opens ("font size 18" → ["font size", "18"]), or null.
  function menuOf(q: string): var {
    const ql = q.toLowerCase();
    for (const name of root.menuNames)
      if (ql === name || ql.startsWith(name + " ")) return [name, q.slice(name.length).trim()];
    return null;
  }
  // A menu's rows, filtered by the rest of the query (all of them, in order, when it's empty).
  function menuQuery(name: string, rest: string, limit: int): var {
    const rows = root.menu(name), rl = rest.toLowerCase();
    if (!rl) return rows.slice(0, limit).map(root.item);
    return rows.map(c => ({ c, s: root.score(rl, c) })).filter(x => x.s >= 0)
      .sort((a, b) => b.s - a.s).slice(0, limit).map(x => root.item(x.c));
  }

  function query(q: string, limit: int): var {
    const m = root.menuOf(q);
    if (m) return root.menuQuery(m[0], m[1], 200);
    if (q.length < 2) return [];
    const ql = q.toLowerCase(), multi = /\s/.test(ql), out = [];
    for (const c of root.commands()) {
      const s = root.score(ql, c);
      if (s >= 3000 || (multi && s >= 0)) out.push({ c, s });
    }
    out.sort((a, b) => b.s - a.s);
    return out.slice(0, limit).map(({ c }) => root.item(c));
  }
}
