import QtQuick
import Quickshell
import "../Helpers/Fuzzy.js" as Fuzzy

// The launcher's help ("?" in run mode, or ^/ anywhere): keys, per-kind shortcuts, what to type, the
// glyphs in the list and the bar's segments. Rows: [section, glyph, title, key, detail].
Scope {
  id: root

  readonly property var sections: ({
    "help:keys": "keys", "help:clip": "clipboard", "help:other": "apps · emoji · answers",
    "help:type": "what to type", "help:glyphs": "glyphs", "help:bar": "bar", "help:global": "anywhere",
  })

  readonly property var rows: [
    ["help:keys", "", "paste (clipboard, emoji, answers) · open (apps)", "↵", "Enter pastes into the window the launcher was opened over (Ctrl+Shift+V in terminals, Ctrl+V elsewhere). With no window focused it only copies."],
    ["help:keys", "", "copy without pasting", "⇧↵", ""],
    ["help:keys", "", "move down / up", "^j ^k", "Also ↓ ↑, ^n ^p, and PgDn PgUp by eight."],
    ["help:keys", "", "all actions for the selection", "^l", "^h or Esc goes back. Each action shows its shortcut, which also works straight from the list."],
    ["help:keys", "", "next / previous mode", "tab ⇧tab", "run → apps → clipboard → emoji."],
    ["help:keys", "", "this help", "^/", "Or type ? on its own in run mode."],
    ["help:keys", "", "close", "esc", ""],
    ["help:clip", "", "search: type:image|link|text|color|file, app:kitty", "", "Matches anywhere in the whole text of every entry."],
    ["help:clip", "", "pin / unpin", "^s", "Pinned entries stay at the top and never expire."],
    ["help:clip", "", "delete from history", "^x", "Stays open on the list."],
    ["help:clip", "", "delete everything copied from the same app", "^⇧x", "Only for entries that know their app. Pins stay."],
    ["help:clip", "", "edit: text in $EDITOR, images in satty", "^e", "satty's Enter copies the edited image as a new entry."],
    ["help:clip", "", "open: link in the browser, image in imv", "^o", ""],
    ["help:clip", "", "save to a file", "^w", "Text to ~/Downloads, images to ~/Pictures."],
    ["help:clip", "", "copy a link as markdown", "^m", "[page title](url)"],
    ["help:clip", "", "copy a link's page title", "^t", ""],
    ["help:clip", "", "copy the text in an image (OCR)", "^r", "tesseract, English."],
    ["help:other", "", "focus the app's window", "^f", "Only while it has one."],
    ["help:other", "", "close the app's window", "^q", "Asks the app to close, like its ✕."],
    ["help:other", "", "copy an emoji's codepoint", "^u", "U+1F600"],
    ["help:type", "", "emoji in run mode", ":name", ":smile, :heart"],
    ["help:type", "", "maths", "2^10 / 3", "qalc: 15% of 80, sqrt(2), log(1000), 0xff to bin."],
    ["help:type", "", "units", "5 km to mi", "A bare quantity converts to the other system: 10 km, 70 kg, 6 ft, 100 °f, 1 gb to mib."],
    ["help:type", "", "currency", "100 usd", "A bare amount lists the other currencies in settings (currencies). Pairs: usd to yen, 100 eur in gbp, ¥5000."],
    ["help:type", "", "dates", "days until dec 25", "days since 2026-01-01, today + 90 days."],
    ["help:type", "", "world clock", "time in tokyo", ""],
    ["help:type", "", "settings: font, size, look, bar segments, clock", "settings", "Rows ending in › open a menu. Straight in: font iosevka, font size 16, look palette, bar clock."],
    ["help:type", "", "bar segments: show, hide, move", "bar", "Enter shows or hides; ^l moves it earlier or later, or to another group."],
    ["help:type", "", "lock, suspend, log out, reboot, shut down", "power", "Reboot and shut down ask for a second Enter."],
    ["help:type", "", "screenshot a region or the screen", "screenshot", "To the clipboard or ~/Pictures/Screenshots (grim, slurp; satty to edit)."],
    ["help:type", "", "bluetooth on / off, connect a paired device", "bt", "\"bt\" or \"bluetooth\" lists them; connecting turns bluetooth on first."],
    ["help:type", "", "prices", "btc · $aapl", "Crypto (CoinGecko) and stocks (Yahoo)."],
    ["help:glyphs", "=", "calculator answer", "", ""],
    ["help:glyphs", "◷", "world clock", "", ""],
    ["help:glyphs", "$", "price", "", ""],
    ["help:glyphs", "⎘", "clipboard text", "", ""],
    ["help:glyphs", "▣", "clipboard image", "", ""],
    ["help:glyphs", "↗", "clipboard link (page card once fetched)", "", ""],
    ["help:glyphs", "›", "action", "", ""],
    ["help:glyphs", "", "pinned clipboard entry", "pinned", "Shown on the right of the row."],
    ["help:bar", "", "drag a segment", "", "Moves it: the green line shows where it lands, in any of the three groups."],
    ["help:bar", "", "workspaces", "", "Click to switch."],
    ["help:bar", "", "tray (dots)", "", "Hover or click to open; click again to unpin."],
    ["help:bar", "", "● mic / cam / scr: an app records or captures", "", "Hover a moment (or click) for which apps."],
    ["help:bar", "", "AI usage: cl claude · cx codex · cx² codex 2 · ag antigravity · go opencode", "", "Percent of the current limit; yellow medium, red high. Hover for each limit, its reset and pace; click to refresh."],
    ["help:bar", "", "cpu / mem: system overview", "", "Hover for load, gpu, memory, swap, every disk and the network; click pins it. Add gpu, temp, swap or net, or drop a graph: bar menu, ^l on sys."],
    ["help:bar", "", "volume", "", "Scroll to change, click to mute."],
    ["help:bar", "", "wifi name and signal, or offline", "", "Hidden on a wired connection."],
    ["help:bar", "", "bat: laptop battery", "", "+ while charging; red under 15%. Hidden without one."],
    ["help:bar", "", "bt: only while bluetooth is on", "", "Shows the connected device and its battery. Click for the bluetooth commands."],
    ["help:bar", "", "☕ on: the screen stays awake", "", "Only while on; click to turn it off. Turn it on from the launcher (coffee)."],
    ["help:bar", "", "notifications", "", "Click (or super n) for the history: ↑↓ / j k pick a card, its letters run its actions, d dismisses, ↵ opens; c clears all, n do not disturb."],
    ["help:bar", "", "clock", "", "Click for the calendar."],
    ["help:global", "", "launcher", "super space", ""],
    ["help:global", "", "clipboard", "super v", ""],
    ["help:global", "", "emoji", "super .", ""],
    ["help:global", "", "notification history", "super n", ""],
  ]

  readonly property var items: rows.map(([section, glyph, title, key, text], i) => ({
    id: "help:" + i, section, kind: "help", icon: "", glyph, image: "", title, key: undefined, badge: key,
    sub: root.sections[section],
    preview: { title, sub: key ? `${root.sections[section]} · ${key}` : root.sections[section], text },
    run: () => {}, keep: true, actions: [],
    hay: [title, key, root.sections[section]].map(f => Fuzzy.prep(f)),
  }))

  function query(q: string): var {
    if (!q) return root.items;
    const ql = q.toLowerCase(), qm = Fuzzy.qmask(ql);
    return root.items.map(x => ({ x, s: Fuzzy.bestP(ql, x.hay, qm) })).filter(h => h.s !== null)
      .sort((a, b) => b.s - a.s).map(h => h.x);
  }
}
