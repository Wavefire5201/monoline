# hairline

A small Quickshell desktop shell for Hyprland in a terminal-like look: Everforest colours, square corners,
1px hairlines, monospace everywhere. One process: bar, notifications, OSD and launcher.

- **Bar** (bottom edge): workspaces, media, window title, tray, privacy (mic / camera / screen share), AI
  usage, CPU / RAM, volume, coffee (idle inhibit), notification count, clock.
  - The tray folds into dots; hover or click to open it (a click pins it open).
  - Clicking the clock opens a calendar. Arrows, PgUp/PgDn or the wheel change month; `t` goes back to
    today.
- **Notifications:** daemon, toasts with keyed actions, history (`c` clear, `n` do not disturb).
- **OSD:** volume and mic, on any change of the default sink or source.
- **Launcher:** two looks (`fzf`, `palette`).
  - Modes: run, apps, clipboard, emoji.
  - Clipboard preview: link cards with the page's banner, full-size images (`^l` → edit in satty),
    text with its line breaks, and details: source app, when copied, chars / words / lines.
  - Run mode also does maths, units, dates, world clocks, crypto and stocks, plus shell commands
    (`font geist`, `look palette`, `coffee on`, `dnd`, `media next`).
  - `:name` in run mode picks an emoji.

## Run

    scripts/run.sh                        # live (qs -p with the allocator setting below)
    scripts/try.sh on | restart | off     # swap noctalia out for hairline on the live desktop, and back
    scripts/dev-nested.sh start           # nested Hyprland on workspace 10 (development)
    scripts/dev-nested.sh run [--dbus]    # hairline inside it; --dbus also runs the notification daemon

Launcher and emoji usage live in
`~/.local/state/hairline` (`HAIRLINE_STATE_DIR`), icon rasters, clipboard thumbnails and link cards in
`~/.cache/hairline` (`HAIRLINE_CACHE_DIR`).

Needs: Quickshell (noctalia-qs 0.0.12 on Qt 6.12), python3, `rsvg-convert`, ImageMagick `magick`,
`cliphist` + `wl-clipboard`, `qalc`, `curl`, `uv` (AI usage collector), PipeWire, Iosevka Nerd Font.

## Settings

Three ways to change them; all take effect at once, no restart:

- **Launcher, run mode:** type `font geist`, `look palette`, `bar opacity 75`, `coffee on`, `dnd`.
- **File:** `~/.config/hairline/settings.json` (`HAIRLINE_CONFIG_DIR`). It is watched, so saving applies.

  | Key | Default | Values |
  |---|---|---|
  | `font` | `iosevka` | see Fonts below |
  | `launcherLook` | `fzf` | `fzf`, `palette` |
  | `barOpacity` | `0.85` | `0.3`–`1` |
  | `currencies` | `["USD","EUR","JPY","GBP","CNY"]` | what "100 usd" converts to in the launcher |
  | `coffee` | `false` | keep the screen awake |
  | `aiOrder` | `claude,codex,codex2,antigravity,opencode` | AI usage segment order |
  | `aiInterval` | `120` | AI usage refresh, seconds |

- **IPC:** `qs -p ~/development/hairline ipc call settings setBarOpacity 0.9` (see IPC below).

## Launcher keys

The full list is in the launcher itself: type `?` in run mode, or press `^/` anywhere.

- `↵` pastes clipboard entries, emoji and answers into the window the launcher was opened over
  (Ctrl+Shift+V in terminals, Ctrl+V elsewhere; only copies when no window is focused); opens apps.
  `⇧↵` copies without pasting.
- `^j` `^k` move (also arrows, `^n` `^p`), `^l` lists every action with its shortcut, `^h` or `Esc` goes back.
- Action shortcuts work straight from the list. Clipboard: `^s` pin, `^x` delete, `^⇧x` delete
  everything from the same app, `^e` edit, `^o` open, `^w` save, `^m` markdown link, `^t` page title,
  `^r` OCR. Apps: `^f` focus its window, `^q` close it. Emoji: `^u` codepoint.
- Pinned clipboard entries stay on top and are backed up in `<stateDir>/pins/`, so they outlive cliphist.

## Keybinds

hairline registers Hyprland global shortcuts, which work without starting a process per keypress:

    hl.bind("SUPER + space", hl.dsp.global("hairline:launcher"))
    hl.bind("SUPER + V", hl.dsp.global("hairline:clipboard"))
    hl.bind("SUPER + period", hl.dsp.global("hairline:emoji"))
    hl.bind("SUPER + N", hl.dsp.global("hairline:history"))

## IPC

    qs -p ~/development/hairline ipc call <target> <function> [arg]

| Target | Functions |
|---|---|
| `launcher` | `toggle`, `open <mode>` (`""` run, `apps`, `clip`, `emoji`), `close`, `isOpen`, `query`, `results`, `selected`, `mode`, `look`, `actionsOpen`, `previewFits`, `openMs`, `scroll <notches>`, `listY`, `toggleMode <mode>`, `previewRows`, `previewText`, `previewImage`, `actionTitles`, `actionTitle` |
| `notifications` | `toggleHistory`, `clear`, `toggleDnd`, `dnd`, `count`, `toasts`, `toastsVisible`, `invokeToast <key>`, `historyOpen` |
| `settings` | `setFont <id>`, `getFont`, `cycleFont`, `listFonts`, `activeFamily`, `setLauncherLook fzf\|palette`, `getLauncherLook`, `setBarOpacity <0.3–1>`, `getBarOpacity` |
| `osd` | `flash vol\|mic`, `visible`, `text` |
| `coffee` | `toggle`, `get` |
| `privacy` | `mic`, `cam`, `screen` |
| `bar` | `segments`, `titleText`, `layout`, `tray`, `trayToggle`, `calendar`, `calendarToggle`, `calendarShift <n>` |
| `wm` | `focus <workspace>` |

Fonts: `iosevka` (default), `commit`, `paper`, `jetbrains`, `geist`, `sfmono`, `monaspace`, `martian`, `plex`,
`maple`, `departure`. Bundled fonts load only when selected.

## Memory

Measured with `scripts/measure-ram.sh` in the nested session (bar, notifications and OSD running; real
clipboard history of ~600 entries). The script prints USS (private), PSS and the JS GC heap. These are
three runs from 2026-12-08, started through `scripts/run.sh`; noctalia v4 on the same machine is ~520 MB
PSS.

| State | USS | PSS |
|---|---|---|
| idle | 42–47 MB | 67–70 MB |
| after 5 app searches | 74–76 MB | 102–103 MB |
| after 3 clipboard opens | 83–88 MB | 113–117 MB |
| after emoji and calculator use too | 85–89 MB | 118 MB |
| 30 s later | 84–89 MB | 117 MB |

- **Under the 100 MB goal**, idle and after launcher use.
- **One jemalloc arena.** qs links jemalloc, which gives threads their own arenas and returns an arena's
  freed pages only when that arena allocates again, so launcher memory piled up in arenas that then sat
  idle: 175–200 MB after a few opens, and 40 MB apart between identical runs. `scripts/run.sh` sets
  `MALLOC_CONF=narenas:1`. It must be in the environment when qs starts (a `pragma Env` comes too late),
  so start hairline through `run.sh`; `tests/t6-launcher.sh` checks for it.
- **Image plugins, ~10 MB, on the first launcher open.** An editable Qt text box asks the Wayland clipboard
  whether it holds text whenever it gains focus or the clipboard changes, and answering that lists every
  image format Qt can read, which loads all ~35 image plugins (heif, exr, pdf…). Loading any local image
  file does the same. Avoiding it would mean a hand-made text box without input-method (fcitx) support.
- **The JS heap is about 10–17 MB** (search indexes and cached rows). `shell.qml` turns off Qt's incremental JS garbage collector
  (`QV4_GC_TIMELIMIT=0`). With it on, the launcher pushed the JS heap to 50–110 MB, which Qt never gives
  back. `tests/t6-launcher.sh` fails if the heap goes above 20 MB.
- **The launcher stays mapped after its first open**, so later opens take 2–13 ms to the first frame
  instead of ~45 ms. Closed, it draws nothing and takes no input or keyboard. Its window, clipboard list
  and emoji data stay in memory; `qalc` still runs only while it is open.
- **Frame rate:** `QSG_RENDER_LOOP=threaded` paces frames to the display (165 fps at 165 Hz, 240 at
  240 Hz). The basic loop managed ~107 fps at 165 Hz. It is a startup setting: restart to pick it up.
- **Software rendering:** `QT_QUICK_BACKEND=software` keeps every window out of the GPU (about 50 MB saved
  per window), at the cost of shader effects.

## Switching over from noctalia (not done yet)

Nothing on the live desktop changes until this is done by hand. noctalia stays installed for rollback.

1. Link the config so `qs -c hairline` works: `ln -s ~/development/hairline ~/.config/quickshell/hairline`.
2. In `dot_config/hypr/hyprland.lua.tmpl` (chezmoi), replace `hl.exec_cmd("qs -c noctalia-shell")` with
   `hl.exec_cmd("~/development/hairline/scripts/run.sh")` (not bare `qs`: see Memory). hairline reads cliphist but does not record the clipboard (noctalia's
   watchers did), so start the watchers in the same block:
   `hl.exec_cmd("wl-paste --type text --watch ~/development/hairline/scripts/clip-store")` and
   `hl.exec_cmd("wl-paste --type image --watch ~/development/hairline/scripts/clip-store")`.
   `clip-store` runs `cliphist store` and also records when and from which app each copy came.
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
