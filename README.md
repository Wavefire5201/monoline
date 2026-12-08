# hairline

A small Quickshell desktop shell for Hyprland in a terminal-like look: Everforest colours, square corners,
1px hairlines, monospace everywhere. One process: bar, notifications, OSD and launcher.

## Run

    qs -p ~/development/hairline          # live
    scripts/dev-nested.sh run             # inside a nested Hyprland on workspace 10 (for development)

Settings live in `~/.config/hairline/settings.json` (`HAIRLINE_CONFIG_DIR` overrides).

## IPC

    qs -p ~/development/hairline ipc call settings setFont commit     # iosevka commit paper jetbrains geist sfmono monaspace martian plex maple departure
    qs -p ~/development/hairline ipc call settings cycleFont
    qs -p ~/development/hairline ipc call settings setLauncherLook palette   # fzf | palette

## Tests

    tests/run.sh
