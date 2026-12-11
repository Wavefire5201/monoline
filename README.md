# monoline

[![ci](https://github.com/Wavefire5201/monoline/actions/workflows/ci.yml/badge.svg)](https://github.com/Wavefire5201/monoline/actions/workflows/ci.yml)
[![license: MIT](https://img.shields.io/badge/license-MIT-a7c080)](LICENSE)
![Quickshell 0.3+](https://img.shields.io/badge/Quickshell-0.3%2B-7fbbb3)
![Hyprland 0.57+](https://img.shields.io/badge/Hyprland-0.57%2B-83c092)
![idle RAM ~45 MB](https://img.shields.io/badge/idle%20RAM-~45%20MB-dbbc7f)

A small Quickshell desktop shell for Hyprland that looks like a terminal: Everforest colours, square
corners, 1 px hairlines, monospace everywhere. A bar, notifications, an OSD and a launcher run in one
process that uses about 45 MB of RAM when idle.

![monoline: the bar and the clipboard launcher](docs/screenshots/desktop.png)

## Features

### Bar

![bar, left half](docs/screenshots/bar-left.png)
![bar, right half](docs/screenshots/bar-right.png)

- The bar shows workspaces, media, the window title, tray, privacy (mic / camera / screen share), CPU /
  RAM, Wi-Fi, battery, bluetooth, screen brightness, volume, coffee (idle inhibit), the notification count
  and the clock.
- You pick which segments show and in what order: drag one along the bar, `bar` in the launcher,
  or `barLeft` / `barCenter` / `barRight` in settings. Hidden segments aren't created at all.
- Segments that have nothing to show hide themselves: media with no player, bluetooth while it's off,
  privacy while nothing records, battery on a desktop, the network on a wired connection, brightness
  with neither a backlight nor a DDC/CI monitor.
- A workspace whose window asks for attention (a browser opening a tab, a chat app) flashes orange, then
  stays orange until you go there.
- With several monitors, each bar lists its own monitor's workspaces and shows the title only for a
  window on that monitor.
- The tray folds into dots. Hover or click to open it; a click pins it open.
- Hovering over CPU / RAM opens a system overview: load, GPU, memory, swap, disks and network.
- One popup shows at a time. Hover opens one after a moment; sliding onto the next segment switches
  at once. A clicked popup, the calendar, a tray menu or the notification list stays until closed.
- The clock opens a calendar.

<p>
<img src="docs/screenshots/calendar.png" alt="calendar" width="380">
<img src="docs/screenshots/toast.png" alt="notification toast" width="420">
<img src="docs/screenshots/osd.png" alt="volume OSD" width="260">
</p>

- **Notifications:** a daemon, toasts that slide in with their actions as buttons, and a history
  (Super+N) you can drive from the keyboard: ↑↓ or j/k pick a card, its letters run its actions
  (`[r] reply`), `d` dismisses it, Enter opens it, `c` clears everything, `n` toggles do-not-disturb.
- **OSD:** shows volume and mic level whenever the default sink or source changes, whatever changed it,
  and the brightness after a `brightness step` or `set`.
- **Brightness:** a laptop backlight through `brightnessctl`, or external monitors over DDC/CI through
  `ddcutil` (no root needed where the i2c devices belong to the logged-in user). Scroll `bri` on the
  bar, click it for the brightness menu, or use the keys below. Every display moves together.
- **Pins:** keep an image on screen, over the windows. `region → pin` (menu › capture, or the
  `pin-region` shortcut) grabs a region and pins it exactly where it was; a screenshot or a clipboard
  image pins with `^t`. Drag to move, scroll to zoom, Ctrl+scroll to fade, double-click or Esc to
  close. Click a pin first for its keys: `c` copies, `s` saves to Screenshots, `e` edits in satty,
  `0` resets the zoom.
- **Screenshots** (menu › capture › screenshots): the Screenshots folder, newest first, with a preview.
  Enter copies one; `^l` lists the rest: pin on screen `^t`, open `^o`, edit `^e`, copy the path `^y`,
  show in the file manager `^f`, delete to the trash `^x`.

### Lock, idle and polkit (opt-in)

All off by default, for setups that already run hyprlock, hypridle and a polkit agent.

- **`lockScreen`:** monoline's own lock screen (Wayland session lock, PAM `login`), used by
  system › lock and `monoline ipc lock lock`. With it off, lock runs hyprlock or `loginctl lock-session`.
  Run one locker at a time: if Hyprland refuses the lock because another holds the session,
  Quickshell drops its Wayland connection and the shell exits.
- **`idleLockMinutes` / `idleOffMinutes`:** lock, or turn the screens off, after that much idle time.
  Idle inhibitors (coffee, a playing video) hold both off.
- **`polkitAgent`:** answers the password prompts of pkexec, systemctl and disk mounts. Polkit takes
  one agent per session, so it stays idle while polkit-kde or polkit-gnome runs.

If the shell exits while locked, Hyprland keeps the session locked and shows its "locker crashed"
screen. With `misc = { allow_session_lock_restore = true }` in your Hyprland config, a restarted monoline
can take the lock back. From another TTY:

    hyprctl --instance 0 dispatch "hl.exec_cmd('monoline')"
    hyprctl --instance 0 dispatch "hl.exec_cmd('monoline ipc lock lock')"

then switch back and unlock.

### Launcher

| | |
|---|---|
| ![clipboard with a link card](docs/screenshots/launcher-clip-link.png) | ![clipboard with an image](docs/screenshots/launcher-clip-image.png) |
| Clipboard: a link with its page card | Clipboard: an image at full size |
| ![calculator](docs/screenshots/launcher-calc.png) | ![emoji](docs/screenshots/launcher-emoji.png) |
| Maths, units, currencies, dates and time zones (qalc) | `:name` picks an emoji |
| ![apps](docs/screenshots/launcher-apps.png) | ![palette look](docs/screenshots/launcher-palette.png) |
| Apps, ranked by use | The same launcher in the `palette` look |
| ![settings menu](docs/screenshots/launcher-settings.png) | ![help screen](docs/screenshots/launcher-help.png) |
| `settings`: rows ending in › open a menu | `?` lists every key and command |

- **Modes:** run, apps, clipboard and emoji. `Tab` cycles between them.
- **Two looks:** `fzf` (list and preview) and `palette` (one centred column).
- **Clipboard history** keeps every copy and searches the whole text of each, fzf-style. `type:image`
  (or `text`, `link`, `color`, `file`) and `app:kitty` narrow it down.
- **Clipboard preview:**
  - links get a card with the page title, description and banner;
  - images are shown at full size;
  - text keeps its line breaks;
  - details show the source app, when it was copied, and characters, words and lines.
- **Enter pastes** into the window the launcher was opened over, once it has focus again; if another window has it by then (the first one closed), the entry is only copied. `⇧↵` only copies.
- **Every entry has actions,** each with a shortcut that works straight from the list: pin, delete, edit,
  open, save, OCR, pin on screen, markdown link, and focus or close an app's window.
- **The menu** (Super+Alt+Space), after Omarchy's: a few short levels instead of one long list.
  - capture, style, toggle, bar, brightness, bluetooth, media, notifications and system, with system last.
  - Enter or → opens a level, and Esc, Backspace or ← goes back.
  - The right column says where each row stands (`on`, `off`, `current`, `Iosevka ›`), and a list of
    choices opens on the current one.
  - Typing searches everything below the level you are on.
  - Reboot and shut down ask for a second Enter.
  - `monoline ipc launcher menu system` opens a level directly; the same call closes it again.
- **Run mode** finds menu rows too, when the query starts a row, its level and the row, or an alias:
  `coffee`, `font size`, `power reboot`, `screenshot`, `bar clock`. A level found this way opens the menu there.
- **Help:** type `?` (or press `^/` anywhere) for every key.

## Install

You need:

- **Hyprland 0.57 or later:** monoline sends Lua dispatches.
- **Quickshell:** upstream 0.3 or later, or the noctalia-qs fork. The full test suite passes on
  upstream 0.3.2 and noctalia-qs 0.0.12, both on Qt 6.12.
- **PipeWire.**
- **Command-line tools:** `python3`, `sqlite3`, `jq`, `wl-clipboard`, `qalc`, `curl`, `rsvg-convert` and
  ImageMagick 7 (`magick`).
- **A font:** Iosevka ships in `assets/fonts` and is the default. Any installed family can be picked
  instead.

Optional:

- `notify-send`;
- `satty`, to edit clipboard images, and `imv`, to open them;
- `timedatectl` (systemd), for world clocks in the calculator;
- `tesseract`, for OCR;
- `grim` and `slurp`, for screenshots and pins;
- `brightnessctl` (a laptop backlight) or `ddcutil` (external monitors over DDC/CI), for brightness;
- `hyprlock`, to lock (otherwise `loginctl lock-session`);
- `uv`, to run an AI usage collector (see Settings).

Actions whose tool isn't installed don't show up.

1. Install it. On Arch, build the package (`/etc/xdg/quickshell/monoline` and a `monoline` command):

   ```sh
   git clone https://github.com/Wavefire5201/monoline && cd monoline/packaging/arch && makepkg -si
   ```

   Or run it from a clone; `bin/monoline` then uses that clone:

   ```sh
   git clone https://github.com/Wavefire5201/monoline ~/.local/share/monoline
   ```

2. Start it from Hyprland with `monoline` (`~/.local/share/monoline/bin/monoline` from a clone) rather
   than bare `qs`: it sets the allocator option that keeps memory down (see Memory). The clipboard
   watchers keep every copy, with when and from which app, in `~/.local/state/monoline/clipboard.db`.
   An existing cliphist history is imported once, and cliphist's own database is left alone.

   ```lua
   hl.exec_cmd("monoline")
   hl.exec_cmd("wl-paste --type text --watch monoline clip-store")
   hl.exec_cmd("wl-paste --type image --watch monoline clip-store")
   ```

3. Bind keys. These are Hyprland global shortcuts, so a keypress starts no process:

   ```lua
   hl.bind("SUPER + space",  hl.dsp.global("monoline:launcher"))
   hl.bind("SUPER + V",      hl.dsp.global("monoline:clipboard"))
   hl.bind("SUPER + period", hl.dsp.global("monoline:emoji"))
   hl.bind("SUPER + N",      hl.dsp.global("monoline:history"))
   hl.bind("SUPER + ALT + space", hl.dsp.global("monoline:menu"))
   hl.bind("SUPER + comma",       hl.dsp.global("monoline:menu-style"))      -- straight into a level:
   hl.bind("SUPER + ALT + P",     hl.dsp.global("monoline:menu-system"))     -- also menu-bluetooth, menu-brightness, menu-screenshots
   hl.bind("SUPER + SHIFT + P",   hl.dsp.global("monoline:pin-region"))      -- pin a region over the windows
   ```

   The OSD follows PipeWire, so plain `wpctl` volume keys are enough. Brightness keys go through monoline,
   which drives the backlight or the monitor and shows the level:

   ```lua
   local monoline = "monoline ipc "
   hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd(monoline .. "brightness step 5"))
   hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(monoline .. "brightness step -5"))
   ```

## Settings

There are three ways to change settings. All of them apply at once, with no restart.

- **From the menu:** style (Super+comma) and toggle, or `font size`, `look palette` and `bar clock`
  typed in run mode.
- **In the file** `~/.config/monoline/settings.json` (`$XDG_CONFIG_HOME`, or `$MONOLINE_CONFIG_DIR`). The file is watched, so
  saving it applies the change.
- **Over IPC:** `monoline ipc settings setBarOpacity 0.9` (see IPC below).

| Key | Default | Values |
|---|---|---|
| `font` | `Iosevka` | any installed font family; `Iosevka` is bundled |
| `fontSize` | `15` | pixels, `10`–`24` |
| `clock24` | `true` | `false` for "7:52pm" |
| `launcherLook` | `fzf` | `fzf`, `palette` |
| `barLeft` | `["workspaces","media"]` | segment names, in order |
| `barCenter` | `["title"]` | |
| `barRight` | `["tray","privacy","ai","sys","network","battery","bt","brightness","volume","coffee","notif","clock"]` | |
| `segmentOptions` | `{}` | per segment, e.g. `{"sys": {"gpu": true, "cpuGraph": false}}`; sys has `cpu`, `cpuGraph`, `mem`, `memGraph`, `gpu`, `temp`, `swap`, `net` (also in the bar menu: `^l` on a segment) |
| `barOpacity` | `0.85` | `0.3`–`1` |
| `currencies` | `["USD","EUR","JPY","GBP","CNY"]` | what "100 usd" converts to |
| `coffee` | `false` | keep the screen awake |
| `aiCollector` | `""` | path to an AI usage collector script; empty hides the segment |
| `aiOrder` | `claude,codex,codex2,antigravity,opencode` | AI usage segment order |
| `aiCodex2Profile` | `""` | passed to the collector as `--codex2-profile`, for a second Codex account |
| `aiInterval` | `120` | AI usage refresh, in seconds |
| `clipboardKeepDays` | `0` | drop clipboard history older than this; `0` keeps it all (pins always stay) |
| `launchPrefix` | `[]` | run apps through a launcher, e.g. `["app2unit", "--"]` or `["uwsm", "app", "--"]` (as `entry.desktop[:action]`); empty runs Exec |
| `lockScreen` | `false` | monoline's own lock screen (see Lock, idle and polkit) |
| `idleLockMinutes` | `0` | lock after this much idle time; `0` off |
| `idleOffMinutes` | `0` | turn the screens off after this much idle time; `0` off |
| `polkitAgent` | `false` | answer polkit password prompts |

Where monoline keeps its files:

- **State** (launcher ranking, emoji use, clipboard history): `~/.local/state/monoline`
  (`$XDG_STATE_HOME`, or `$MONOLINE_STATE_DIR`).
- **Caches** (icons, thumbnails, link cards): `~/.cache/monoline` (`$XDG_CACHE_HOME`, or
  `$MONOLINE_CACHE_DIR`).

What goes online:

- **Link cards:** the clipboard preview fetches a copied link's page, through `scripts/link-fetch.py`,
  which refuses private and local addresses. Links that look one-time or secret are never fetched.
- **Prices:** `btc` or `$aapl` in run mode ask CoinGecko or Yahoo Finance, cached for a minute.
- **The AI segment** runs the collector you set, if any.

## IPC

    monoline ipc <target> <function> [arg]      # qs ipc call, against the running monoline

| Target | Functions |
|---|---|
| `launcher` | `toggle`, `open <mode>` (`""` run, `apps`, `clip`, `emoji`), `close`, `toggleMode <mode>`, `search <text>` (run mode with the text typed in), `menu <path>` (`""`, `system`, `style/font`; again closes) |
| `notifications` | `toggleHistory`, `clear`, `toggleDnd`, `dnd`, `count` |
| `settings` | `setFont <family>`, `getFont`, `listFonts`, `setLauncherLook fzf\|palette`, `setBarOpacity <0.3–1>` |
| `osd` | `flash vol\|mic\|bri` |
| `brightness` | `step <percent>` (negative to dim), `set <percent>`, `get`, `available`, `backend` (`backlight`, `ddc` or empty), `refresh` (after using the monitor's own buttons) |
| `coffee` | `toggle`, `get` |
| `pin` | `region` (select one and pin it), `file <path>`, `clear`, `count` |
| `bar` | `trayToggle`, `calendarToggle`, `sysToggle` |
| `wm` | `focus <workspace>` |
| `lock` | `lock`, `isLocked` |

A `debug` target, which the tests use to inspect state, exists only when the shell starts with `MONOLINE_DEBUG=1` (`scripts/dev-nested.sh` sets it): it returns launcher results, clipboard rows and window titles. `qs ipc show` lists the targets.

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
  MB). `bin/monoline` sets `MALLOC_CONF=narenas:1` before qs starts; a QML `pragma Env` would come too
  late.
- **Non-incremental JS garbage collection** (`QV4_GC_TIMELIMIT=0`). The incremental collector let the
  launcher's JS heap reach 50–110 MB and never gave it back; this one keeps it at 10–17 MB.
- **The launcher stays mapped after its first open,** so later opens take 2–13 ms to the first frame.
  Closed, it draws nothing and takes no input.
- **What can't be avoided:** about 10 MB of Qt image plugins load on the first launcher open. Any editable
  Qt text box asks the clipboard for its formats, and answering lists every image format Qt can read.

## Development

    scripts/dev-nested.sh start         # a nested Hyprland on workspace 10, with a headless 2560x1440 output
    scripts/dev-nested.sh run [--dbus]  # monoline inside it; --dbus gives it a private session bus
    tests/run.sh --unit                 # node and script tests (what CI runs)
    tests/run.sh                        # those, then t1–t20 against the nested session
    scripts/screenshots.sh              # regenerate docs/screenshots from fixed data
    scripts/lint.sh [--fix]             # qmllint, biome, ruff, shellcheck, shfmt
    scripts/install [--quick]           # lint and test, then install the last commit as a package and restart
    scripts/dev-live on|off|status      # run the live bar from this checkout (saves hot-reload it), or not

`dev-live on` links `~/.config/quickshell/monoline` to the checkout, which Quickshell prefers over the
installed copy, so `monoline`, its keybinds and `monoline ipc` all use the checkout until `dev-live off`.

The nested tests use their own config, state, cache and clipboard history, and never touch the running
shell. Two exceptions: `t3` and `t5` read the real session bus and default sink, and `t5` nudges the volume
(1%, then one 5% bar step) and puts it back. The nested harness assumes a 2560x1440 test output and workspace 10.

## Credits

- Colours: [Everforest](https://github.com/sainnhe/everforest) by sainnhe.
- `assets/emoji.json` and the privacy-indicator stream logic come from
  [noctalia-shell](https://github.com/noctalia-dev/noctalia-shell) (MIT, see `assets/NOTICE.md`).
- Iosevka by Belleve Invis, under the SIL Open Font License; see `assets/fonts/LICENSES.md`.

## License

[MIT](LICENSE)
