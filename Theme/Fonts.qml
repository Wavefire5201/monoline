pragma Singleton
import QtQuick
import Quickshell
import qs.Services

// The font switcher list. Installed fonts are referenced by family; bundled ones (assets/fonts, OFL) are loaded
// only while selected, which saves ~15 MB over loading all of them.
Singleton {
  id: root

  readonly property string dir: Quickshell.env("HAIRLINE_FONT_DIR") ? "file://" + Quickshell.env("HAIRLINE_FONT_DIR") : Qt.resolvedUrl("../assets/fonts/")
  readonly property string fallback: "Iosevka Nerd Font"

  // { id, name, family, files? } in switcher order. `files` marks a bundled font.
  readonly property var list: [
    { id: "iosevka",   name: "Iosevka",        family: "Iosevka Nerd Font" },
    { id: "commit",    name: "Commit Mono",    family: "CommitMono",       files: ["commit-mono-400.woff2", "commit-mono-600.woff2"] },
    { id: "paper",     name: "Paper Mono",     family: "Paper Mono",       files: ["paper-mono-400.ttf", "paper-mono-600.ttf"] },
    { id: "jetbrains", name: "JetBrains Mono", family: "JetBrainsMono Nerd Font" },
    { id: "geist",     name: "Geist Mono",     family: "GeistMono Nerd Font" },
    { id: "sfmono",    name: "SF Mono",        family: "SFMono Nerd Font Mono" },
    { id: "monaspace", name: "Monaspace Neon", family: "Monaspace Neon",   files: ["monaspace-neon-400.woff2", "monaspace-neon-600.woff2"] },
    { id: "martian",   name: "Martian Mono",   family: "Martian Mono SemiExpanded", files: ["martian-mono-400.ttf", "martian-mono-600.ttf"] },
    { id: "plex",      name: "IBM Plex Mono",  family: "IBM Plex Mono",    files: ["ibm-plex-mono-400.ttf", "ibm-plex-mono-600.ttf"] },
    { id: "maple",     name: "Maple Mono",     family: "Maple Mono",       files: ["maple-mono-400.ttf", "maple-mono-600.ttf"] },
    { id: "departure", name: "Departure Mono", family: "Departure Mono",   files: ["departure-mono-400.woff2"] },
  ]

  readonly property var current: find(Settings.font)
  // A bundled font counts once its first file is loaded (Instantiator.object notifies, objectAt() doesn't);
  // an installed one only if the family exists. Otherwise the fallback, never Qt's proportional default.
  readonly property bool currentReady: current?.files ? loaders.object?.status === FontLoader.Ready
                                                      : Qt.fontFamilies().includes(current?.family ?? "")
  readonly property string family: current && currentReady ? current.family : fallback

  Instantiator {
    id: loaders
    model: root.current?.files ?? []
    delegate: FontLoader {
      required property string modelData
      source: root.dir + modelData
      onStatusChanged: if (status === FontLoader.Error) console.warn(`font file failed to load: ${modelData}`)
    }
  }

  function find(id: string): var { return root.list.find(f => f.id === id) ?? null; }

  function next(id: string): string {
    const i = root.list.findIndex(f => f.id === id);
    return root.list[(i + 1) % root.list.length].id;
  }
}
