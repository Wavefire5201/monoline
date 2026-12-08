//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Theme
import qs.Services

ShellRoot {
  IpcHandler {
    target: "settings"
    function setFont(id: string): void { Settings.setFont(id); }
    function getFont(): string { return Settings.font; }
    function cycleFont(): void { Settings.setFont(Fonts.next(Settings.font)); }
    function listFonts(): string { return Fonts.list.map(f => `${f.id}\t${f.name}\t${f.family || "(not loaded)"}`).join("\n"); }
    function setLauncherLook(look: string): void { Settings.setLauncherLook(look); }
    function getLauncherLook(): string { return Settings.launcherLook; }
  }
}
