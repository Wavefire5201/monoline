pragma Singleton
import QtQuick
import Quickshell

// The font switcher list. Installed fonts are referenced by family; the rest ship in assets/fonts (OFL).
Singleton {
  id: root

  readonly property string dir: Qt.resolvedUrl("../assets/fonts/")

  FontLoader { id: commit;    source: root.dir + "commit-mono-400.woff2" }
  FontLoader {                source: root.dir + "commit-mono-600.woff2" }
  FontLoader { id: paper;     source: root.dir + "paper-mono-400.ttf" }
  FontLoader {                source: root.dir + "paper-mono-600.ttf" }
  FontLoader { id: monaspace; source: root.dir + "monaspace-neon-400.woff2" }
  FontLoader {                source: root.dir + "monaspace-neon-600.woff2" }
  FontLoader { id: martian;   source: root.dir + "martian-mono-400.ttf" }
  FontLoader {                source: root.dir + "martian-mono-600.ttf" }
  FontLoader { id: plex;      source: root.dir + "ibm-plex-mono-400.ttf" }
  FontLoader {                source: root.dir + "ibm-plex-mono-600.ttf" }
  FontLoader { id: maple;     source: root.dir + "maple-mono-400.ttf" }
  FontLoader {                source: root.dir + "maple-mono-600.ttf" }
  FontLoader { id: departure; source: root.dir + "departure-mono-400.woff2" }

  readonly property string fallback: "Iosevka Nerd Font"

  // { id, name, family } in switcher order; family is "" while a bundled font is still loading or failed.
  readonly property var list: [
    { id: "iosevka",   name: "Iosevka",        family: "Iosevka Nerd Font" },
    { id: "commit",    name: "Commit Mono",    family: root.ready(commit) },
    { id: "paper",     name: "Paper Mono",     family: root.ready(paper) },
    { id: "jetbrains", name: "JetBrains Mono", family: "JetBrainsMono Nerd Font" },
    { id: "geist",     name: "Geist Mono",     family: "GeistMono Nerd Font" },
    { id: "sfmono",    name: "SF Mono",        family: "SFMono Nerd Font Mono" },
    { id: "monaspace", name: "Monaspace Neon", family: root.ready(monaspace) },
    { id: "martian",   name: "Martian Mono",   family: root.ready(martian) },
    { id: "plex",      name: "IBM Plex Mono",  family: root.ready(plex) },
    { id: "maple",     name: "Maple Mono",     family: root.ready(maple) },
    { id: "departure", name: "Departure Mono", family: root.ready(departure) },
  ]

  function ready(loader): string { return loader.status === FontLoader.Ready ? loader.name : ""; }

  function find(id: string): var { return root.list.find(f => f.id === id) ?? null; }

  function family(id: string): string { return root.find(id)?.family || root.fallback; }

  function next(id: string): string {
    const i = root.list.findIndex(f => f.id === id);
    return root.list[(i + 1) % root.list.length].id;
  }
}
