# hairline

A small Quickshell desktop shell for Hyprland in a terminal-like look: Everforest colours, square corners,
1px hairlines, monospace everywhere. One process: bar, notifications, OSD and launcher.

- **Bar:** workspaces, media, window title, tray, privacy (mic / camera / screen share), AI usage, CPU / RAM,
  volume, coffee (idle inhibit), notification count, clock.
- **Notifications:** daemon, toasts with keyed actions, history (`c` clear, `n` do not disturb).
- **OSD:** volume and mic, on any change of the default sink or source.
- **Launcher:** two looks (`fzf`, `palette`).
  - Modes: run, apps, clipboard (link cards and image thumbnails), emoji.
  - Run mode also does maths, units, dates, world clocks, crypto and stocks, plus shell commands
    (`font geist`, `look palette`, `coffee on`, `dnd`, `media next`).
  - `:name` in run mode picks an emoji.

## Run

    qs -p ~/development/hairline          # live
    scripts/try.sh on | off               # swap noctalia out for hairline on the live desktop, and back
    scripts/dev-nested.sh start           # nested Hyprland on workspace 10 (development)
    scripts/dev-nested.sh run [--dbus]    # hairline inside it; --dbus also runs the notification daemon

Settings live in `~/.config/hairline/settings.json` (`HAIRLINE_CONFIG_DIR`), launcher and emoji usage in
`~/.local/state/hairline` (`HAIRLINE_STATE_DIR`), icon rasters, clipboard thumbnails and link cards in
`~/.cache/hairline` (`HAIRLINE_CACHE_DIR`).

Needs: Quickshell (noctalia-qs 0.0.12 on Qt 6.12), python3, `rsvg-convert`, ImageMagick `magick`,
`cliphist` + `wl-clipboard`, `qalc`, `curl`, `uv` (AI usage collector), PipeWire, Iosevka Nerd Font.

## Launcher keys

| Key | Does |
|---|---|
| type | filter |
| `↑` `↓`, `^n` `^p`, `^j` | move |
| `PgUp` `PgDn` | move by 8 |
| `↵` | open / copy / run |
| `^k` | actions for the selection |
| `Tab` / `Shift+Tab` | next / previous mode (run → apps → clipboard → emoji) |
| `Esc` | close (or close the actions list) |

## IPC

    qs -p ~/development/hairline ipc call <target> <function> [arg]

| Target | Functions |
|---|---|
| `launcher` | `toggle`, `open <mode>` (`""` run, `apps`, `clip`, `emoji`), `close`, `isOpen`, `query`, `results`, `selected`, `mode`, `look`, `actionsOpen`, `previewFits` |
| `notifications` | `toggleHistory`, `clear`, `toggleDnd`, `dnd`, `count`, `toasts`, `toastsVisible`, `invokeToast <key>`, `historyOpen` |
| `settings` | `setFont <id>`, `getFont`, `cycleFont`, `listFonts`, `activeFamily`, `setLauncherLook fzf\|palette`, `getLauncherLook` |
| `osd` | `flash vol\|mic`, `visible`, `text` |
| `coffee` | `toggle`, `get` |
| `privacy` | `mic`, `cam`, `screen` |
| `bar` | `segments`, `titleText`, `layout` |
| `wm` | `focus <workspace>` |

Fonts: `iosevka` (default), `commit`, `paper`, `jetbrains`, `geist`, `sfmono`, `monaspace`, `martian`, `plex`,
`maple`, `departure`. Bundled fonts load only when selected.

## Memory

Measured with `scripts/measure-ram.sh` in the nested session (bar, notifications and OSD running; real
clipboard history of ~600 entries). The script prints USS (private), PSS and the JS GC heap. These are
three runs from 2026-12-07; noctalia v4 on the same machine is ~520 MB PSS.

| State | USS | PSS |
|---|---|---|
| idle | 70–77 MB | 89–95 MB |
| after 5 app searches | 89–95 MB | 109–116 MB |
| after 3 clipboard opens | 94–126 MB | 115–148 MB |
| after emoji and calculator use too | 100–131 MB | 120–152 MB |

- **Idle is under the 100 MB goal.** App searches usually stay under it too.
- **The JS heap stays at about 4 MB.** `shell.qml` turns off Qt's incremental JS garbage collector
  (`QV4_GC_TIMELIMIT=0`). With it on, the launcher pushed the JS heap to 50–110 MB, which Qt never gives
  back. `tests/t6-launcher.sh` fails if the heap goes above 20 MB.
- **What goes over, and why:** in about two of three runs, the first clipboard open adds one ~28 MB
  anonymous block. Its pages are all zeros but have been written to.
  - It does not grow with more opens.
  - It is not window buffers. The surfaces are 2560×29 and 920×440.
  - It is not the link-card images (the largest decodes to 7 MB), not emoji glyphs, and not the
    card-arrival refreshes.
  - The cause is still open. `QT_QUICK_BACKEND=software` keeps every window out of the GPU
    (about 50 MB saved per window), at the cost of shader effects.
- **The launcher's memory lives only while it is open:** the window, the clipboard list, the calculator
  (`qalc` runs only while the launcher is open) and the emoji data. Qt keeps compiled types and some
  caches after it closes.

## Switching over from noctalia (not done yet)

Nothing on the live desktop changes until this is done by hand. noctalia stays installed for rollback.

1. Link the config so `qs -c hairline` works: `ln -s ~/development/hairline ~/.config/quickshell/hairline`.
2. In `dot_config/hypr/hyprland.lua.tmpl` (chezmoi), replace `hl.exec_cmd("qs -c noctalia-shell")` with
   `hl.exec_cmd("qs -c hairline")`. hairline reads cliphist but does not record the clipboard (noctalia's
   watchers did), so start the watchers in the same block:
   `hl.exec_cmd("wl-paste --type text --watch cliphist store")` and
   `hl.exec_cmd("wl-paste --type image --watch cliphist store")`.
3. In `dot_config/hypr/keybinds.lua`:

   ```lua
   local hairline = "qs -c hairline ipc call "
   hl.bind(mod("space"),  exec(hairline .. "launcher toggle"))
   hl.bind(mod("V"),      exec(hairline .. "launcher open clip"))
   hl.bind(mod("period"), exec(hairline .. "launcher open emoji"))
   hl.bind(mod("N"),      exec(hairline .. "notifications toggleHistory"))
   -- volume keys: the OSD follows PipeWire, so plain wpctl is enough
   hl.bind("XF86AudioRaiseVolume", exec("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"), media)
   hl.bind("XF86AudioLowerVolume", exec("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), media)
   hl.bind("XF86AudioMute",        exec("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), media)
   hl.bind("XF86AudioMicMute",     exec("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), media)
   ```

   noctalia's control centre, settings panel, wallpaper, network, Bluetooth, session menu, brightness and
   jisho binds have no hairline equivalent yet.
4. `chezmoi apply`, then `chezmoi status` should be clean. Rollback: restore the two lines.

## Tests

    tests/run.sh          # node unit tests, script tests, then t1–t8 in the nested session

The nested tests use private config, state, cache and cliphist databases. They never touch the live
shell. `t3` and `t5` read the real session bus and the real default sink; `t5` moves the volume 1%
and restores it.

`assets/emoji.json` comes from noctalia (MIT, see `assets/NOTICE.md`).
