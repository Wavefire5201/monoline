import QtQuick
import Quickshell
import qs.Services
import qs.Theme
import "../Helpers/Fuzzy.js" as Fuzzy

// Shell commands in run mode: font, launcher look, coffee, media, notifications. A command shows only
// on a strong match (prefix, word start, substring) or a multi-word query ("font geist", "coffee on"),
// so a two-letter app search like "fi" isn't buried under "font: …" rows.
Scope {
  id: root

  function commands(): var {
    const c = [];
    for (const f of Fonts.list)
      c.push({ key: "font:" + f.id, title: `font: ${f.name}`, sub: Settings.font === f.id ? "current font" : "switch font",
               run: () => Settings.setFont(f.id) });
    for (const look of ["fzf", "palette"])
      c.push({ key: "look:" + look, title: `look: ${look}`, sub: Settings.launcherLook === look ? "current launcher look" : "switch launcher look",
               run: () => Settings.setLauncherLook(look) });
    for (const pct of [100, 90, 85, 75, 60])
      c.push({ key: "opacity:" + pct, title: `bar opacity: ${pct}%`, sub: Math.round(Settings.barOpacity * 100) === pct ? "current" : "set bar opacity",
               aliases: ["transparency"], run: () => Settings.setBarOpacity(pct / 100) });
    for (const on of [true, false])
      c.push({ key: "coffee:" + on, title: `coffee: ${on ? "on" : "off"}`, sub: `keep the screen awake (now ${Settings.coffee ? "on" : "off"})`,
               aliases: ["caffeine", "idle inhibit"], run: () => Settings.coffee = on });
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

  function query(q: string, limit: int): var {
    if (q.length < 2) return [];
    const ql = q.toLowerCase(), multi = /\s/.test(ql), out = [];
    for (const c of root.commands()) {
      const s = Math.max(...[c.title, ...(c.aliases ?? [])].map(f => Fuzzy.score(ql, f.toLowerCase(), true) ?? -1));
      if (s >= 3000 || (multi && s >= 0)) out.push({ c, s });
    }
    out.sort((a, b) => b.s - a.s);
    return out.slice(0, limit).map(({ c }) => ({
      id: "cmd:" + c.key, section: "commands", kind: "cmd", icon: "", glyph: "›", image: "",
      title: c.title, sub: c.sub, preview: { title: c.title, sub: c.sub, text: "" },
      run: c.run, actions: [{ id: "cmd:" + c.key + ":run", title: "run", run: c.run }],
    }));
  }
}
