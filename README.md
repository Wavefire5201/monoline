# hairline

[![ci](https://github.com/Wavefire5201/hairline/actions/workflows/ci.yml/badge.svg)](https://github.com/Wavefire5201/hairline/actions/workflows/ci.yml)
[![license: MIT](https://img.shields.io/badge/license-MIT-a7c080)](LICENSE)
![Quickshell](https://img.shields.io/badge/Quickshell-Qt%206.12-7fbbb3)
![Hyprland 0.57+](https://img.shields.io/badge/Hyprland-0.57%2B-83c092)
![idle RAM ~45 MB](https://img.shields.io/badge/idle%20RAM-~45%20MB-dbbc7f)

A small Quickshell desktop shell for Hyprland that looks like a terminal: Everforest colours, square
corners, 1 px hairlines, monospace everywhere. A bar, notifications, an OSD and a launcher run in one
process that uses about 45 MB of RAM when idle.

![hairline: the bar and the clipboard launcher](docs/screenshots/desktop.png)

## Features

### Bar

![bar, left half](docs/screenshots/bar-left.png)
![bar, right half](docs/screenshots/bar-right.png)

- The bar shows workspaces, media, the window title, tray, privacy (mic / camera / screen share), CPU /
  RAM, volume, bluetooth, coffee (idle inhibit), the notification count and the clock.
- Segments that have nothing to show hide themselves: media with no player, bluetooth while it's off,
  privacy while nothing records.
- The tray folds into dots. Hover or click to open it; a click pins it open.
- Hovering over CPU / RAM opens a system overview: load, GPU, memory, swap, disks and network.
- The clock opens a calendar.

<p>
<img src="docs/screenshots/calendar.png" alt="calendar" width="380">
<img src="docs/screenshots/toast.png" alt="notification toast" width="420">
<img src="docs/screenshots/osd.png" alt="volume OSD" width="260">
</p>

- **Notifications:** a daemon, toasts with their actions as `[r] reply`-style buttons, and a history
  with clear and do-not-disturb.
- **OSD:** shows volume and mic level whenever the default sink or source changes, whatever changed it.

### Launcher

| | |
|---|---|
| ![clipboard with a link card](docs/screenshots/launcher-clip-link.png) | ![clipboard with an image](docs/screenshots/launcher-clip-image.png) |
| Clipboard: a link with its page card | Clipboard: an image at full size |
| ![calculator](docs/screenshots/launcher-calc.png) | ![emoji](docs/screenshots/launcher-emoji.png) |
| Maths, units, currencies, dates and time zones (qalc) | `:name` picks an emoji |
| ![apps](docs/screenshots/launcher-apps.png) | ![palette look](docs/screenshots/launcher-palette.png) |
| Apps, ranked by use | The same launcher in the `palette` look |

- **Modes:** run, apps, clipboard and emoji. `Tab` cycles between them.
- **Two looks:** `fzf` (list and preview) and `palette` (one centred column).
- **Clipboard preview:**
  - links get a card with the page title, description and banner;
  - images are shown at full size;
  - text keeps its line breaks;
  - details show the source app, when it was copied, and characters, words and lines.
- **Enter pastes** into the window the launcher was opened over; `⇧↵` only copies.
- **Every entry has actions,** each with a shortcut that works straight from the list: pin, delete, edit,
  open, save, OCR, markdown link, and focus or close an app's window.
- **Run mode** also takes commands: `font geist`, `look palette`, `bar opacity 75`, `coffee on`, `dnd`,
  `media next`, `bluetooth`.
- **Help:** type `?` (or press `^/` anywhere) for every key.

![help screen](docs/screenshots/launcher-help.png)

## Install

You need:

- **Hyprland 0.57 or later:** hairline sends Lua dispatches.
- **Quickshell:** tested on the noctalia-qs build (0.0.12, Qt 6.12).
- **PipeWire.**
- **Command-line tools:** `python3`, `jq`, `cliphist`, `wl-clipboard`, `qalc`, `curl`, `rsvg-convert` and
  ImageMagick 7 (`magick`).
- **A monospace font:** Iosevka Nerd Font is the default. Seven more fonts ship in `assets/fonts`.

Optional:

- `notify-send`;
- `satty`, to edit clipboard images, and `imv`, to open them;
- `timedatectl` (systemd), for world clocks in the calculator;
- `tesseract`, for OCR;
- `uv`, to run an AI usage collector (see Settings).

1. Clone the repository:

   ```sh
   git clone https://github.com/Wavefire5201/hairline ~/.local/share/hairline
   ```

2. Start it from Hyprland. Use `scripts/run.sh` rather than bare `qs`: it sets the allocator option that
   keeps memory down (see Memory). The clipboard watchers fill cliphist. `clip-store` also records when
   each copy was made and from which app.

   ```lua
   hl.exec_cmd("~/.local/share/hairline/scripts/run.sh")
   hl.exec_cmd("wl-paste --type text --watch ~/.local/share/hairline/scripts/clip-store")
   hl.exec_cmd("wl-paste --type image --watch ~/.local/share/hairline/scripts/clip-store")
   ```

3. Bind keys. These are Hyprland global shortcuts, so a keypress starts no process:

   ```lua
   hl.bind("SUPER + space",  hl.dsp.global("hairline:launcher"))
   hl.bind("SUPER + V",      hl.dsp.global("hairline:clipboard"))
   hl.bind("SUPER + period", hl.dsp.global("hairline:emoji"))
   hl.bind("SUPER + N",      hl.dsp.global("hairline:history"))
   ```

   The OSD follows PipeWire, so plain `wpctl` volume keys are enough.

## Settings

There are three ways to change settings. All of them apply at once, with no restart.

- **From the launcher:** type `font geist`, `look palette`, `bar opacity 75` or `coffee on` in run mode.
- **In the file** `~/.config/hairline/settings.json` (or `$HAIRLINE_CONFIG_DIR`). The file is watched, so
  saving it applies the change.
- **Over IPC:** `qs -p ~/.local/share/hairline ipc call settings setBarOpacity 0.9` (see IPC below).

| Key | Default | Values |
|---|---|---|
| `font` | `iosevka` | `iosevka`, `commit`, `paper`, `jetbrains`, `geist`, `sfmono`, `monaspace`, `martian`, `plex`, `maple`, `departure` |
| `launcherLook` | `fzf` | `fzf`, `palette` |
| `barOpacity` | `0.85` | `0.3`–`1` |
| `currencies` | `["USD","EUR","JPY","GBP","CNY"]` | what "100 usd" converts to |
| `coffee` | `false` | keep the screen awake |
| `aiCollector` | `""` | path to an AI usage collector script; empty hides the segment |
| `aiOrder` | `claude,codex,codex2,antigravity,opencode` | AI usage segment order |
| `aiInterval` | `120` | AI usage refresh, in seconds |

Where hairline keeps its files:

- **State** (launcher ranking, emoji use, clipboard pins): `~/.local/state/hairline`
  (`$HAIRLINE_STATE_DIR`).
- **Caches** (icons, thumbnails, link cards): `~/.cache/hairline` (`$HAIRLINE_CACHE_DIR`).

## IPC

    qs -p ~/.local/share/hairline ipc call <target> <function> [arg]

| Target | Functions |
|---|---|
| `launcher` | `toggle`, `open <mode>` (`""` run, `apps`, `clip`, `emoji`), `close`, `toggleMode <mode>` |
| `notifications` | `toggleHistory`, `clear`, `toggleDnd`, `dnd`, `count` |
| `settings` | `setFont <id>`, `cycleFont`, `listFonts`, `setLauncherLook fzf\|palette`, `setBarOpacity <0.3–1>` |
| `osd` | `flash vol\|mic` |
| `coffee` | `toggle`, `get` |
| `bar` | `trayToggle`, `calendarToggle`, `sysToggle` |
| `wm` | `focus <workspace>` |

There are more functions than these. The tests use them to inspect state, and `qs ipc show` lists them
all.

## Memory

The numbers come from `scripts/measure-ram.sh` in a nested Hyprland session, with the bar, notifications
and OSD running and ~600 clipboard entries. They are three runs from 2026-12-08:

| State | USS (private) | PSS |
|---|---|---|
| idle | 42–47 MB | 67–70 MB |
| after 5 app searches | 74–76 MB | 102–103 MB |
| after 3 clipboard opens | 83–88 MB | 113–117 MB |
| after emoji and calculator use too | 85–89 MB | 118 MB |

How it stays small:

- **Software rendering.** `QT_QUICK_BACKEND=software` keeps every window off the GPU, which saves about
  50 MB per window. The flat look needs no shaders.
- **One allocator arena.** Quickshell links jemalloc, which gives each thread its own arena. An arena
  returns freed memory only when it next allocates, so launcher memory piled up in idle arenas (175–200
  MB). `scripts/run.sh` sets `MALLOC_CONF=narenas:1` before qs starts; a QML `pragma Env` would come too
  late.
- **Non-incremental JS garbage collection** (`QV4_GC_TIMELIMIT=0`). The incremental collector let the
  launcher's JS heap reach 50–110 MB and never gave it back. It now stays at 10–17 MB.
- **The launcher stays mapped after its first open,** so later opens take 2–13 ms to the first frame.
  Closed, it draws nothing and takes no input.
- **What can't be avoided:** about 10 MB of Qt image plugins load on the first launcher open. Any editable
  Qt text box asks the clipboard for its formats, and answering lists every image format Qt can read.

## Development

    scripts/dev-nested.sh start         # a nested Hyprland on workspace 10, with a headless 2560x1440 output
    scripts/dev-nested.sh run [--dbus]  # hairline inside it; --dbus gives it a private session bus
    tests/run.sh --unit                 # node and script tests (what CI runs)
    tests/run.sh                        # those, then t1–t9 against the nested session
    scripts/screenshots.sh              # regenerate docs/screenshots from fixed data

The nested tests use their own config, state, cache and cliphist database, and never touch the running
shell. Two exceptions: `t3` and `t5` read the real session bus and default sink, and `t5` moves the volume
by 1% and puts it back. The nested harness assumes a 2560x1440 test output and workspace 10.

## Credits

- Colours: [Everforest](https://github.com/sainnhe/everforest) by sainnhe.
- `assets/emoji.json` and the privacy-indicator stream logic come from
  [noctalia-shell](https://github.com/noctalia-dev/noctalia-shell) (MIT, see `assets/NOTICE.md`).
- Bundled fonts are under the SIL Open Font License; see `assets/fonts/LICENSES.md`.

## License

[MIT](LICENSE)
