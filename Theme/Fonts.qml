pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Services

// The font is any installed family (Settings.font). Iosevka ships in assets/fonts (OFL) and is loaded
// only when it's picked and no system font has that family, or when the picked family is missing.
Singleton {
  id: root

  readonly property string dir: Quickshell.env("MONOLINE_FONT_DIR") ? "file://" + Quickshell.env("MONOLINE_FONT_DIR") : Qt.resolvedUrl("../assets/fonts/")
  readonly property string bundled: "Iosevka"
  readonly property var files: ["iosevka-400.woff2", "iosevka-600.woff2"]
  // Font ids from before fonts were picked by family, and the family each meant.
  readonly property var legacy: ({ iosevka: "Iosevka Nerd Font", commit: "CommitMono", paper: "Paper Mono", jetbrains: "JetBrainsMono Nerd Font",
    geist: "GeistMono Nerd Font", sfmono: "SFMono Nerd Font Mono", monaspace: "Monaspace Neon", martian: "Martian Mono SemiExpanded",
    plex: "IBM Plex Mono", maple: "Maple Mono", departure: "Departure Mono" })

  // Installed families, read once before the bundled font can add itself to the list.
  readonly property var system: Qt.fontFamilies()
  function resolve(name: string): string { return root.legacy[name] ?? name; }
  function known(name: string): bool { const f = root.resolve(name); return f === root.bundled || root.system.includes(f); }

  readonly property string wanted: resolve(Settings.font)
  readonly property bool installed: system.includes(wanted)
  readonly property bool needBundled: !installed
  readonly property bool bundledReady: loaders.object?.status === FontLoader.Ready
  // A missing family falls back to the bundled Iosevka, then fontconfig's monospace; never a proportional font.
  readonly property string family: installed ? wanted : bundledReady ? bundled : "monospace"

  Instantiator {
    id: loaders
    model: root.needBundled ? root.files : []
    delegate: FontLoader {
      required property string modelData
      source: root.dir + modelData
      onStatusChanged: if (status === FontLoader.Error) console.warn(`font file failed to load: ${modelData}`)
    }
  }

  // Monospace families (fontconfig), read the first time the font list is asked for.
  property var mono: []
  Process {
    id: monoProc
    command: ["fc-list", ":spacing=mono", "family"]
    stdout: StdioCollector { onStreamFinished: root.mono = [...new Set(text.split("\n").map(l => l.split(",")[0].trim()).filter(Boolean))] }
  }
  // Families that can set English text. Emoji and symbol fonts aren't (fontconfig calls Noto Color Emoji
  // monospace), and picking one garbles every label in the shell.
  property var text: []
  Process {
    id: textProc
    command: ["fc-list", ":lang=en", "family"]
    stdout: StdioCollector { onStreamFinished: root.text = [...new Set([].concat(...text.split("\n").map(l => l.split(","))).map(f => f.trim()).filter(Boolean))] }
  }
  // Every text family for the font menu: Iosevka, then monospace ones, then the rest, each A–Z.
  function families(): var {
    if (!root.mono.length && !monoProc.running) monoProc.running = true;
    if (!root.text.length && !textProc.running) textProc.running = true;
    const mono = new Set(root.mono), text = new Set(root.text);
    const sorted = [...new Set(root.system)].filter(f => f !== root.bundled && (!text.size || text.has(f))).sort((a, b) => a.localeCompare(b));
    return [root.bundled].concat(sorted.filter(f => mono.has(f)), sorted.filter(f => !mono.has(f)));
  }
  function isMono(family: string): bool { return family === root.bundled || root.mono.includes(family); }
}
