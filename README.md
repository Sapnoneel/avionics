# avionics

**Circuit-board shell for Hyprland: decoding lockscreens, glyph streams, ASCII rain.**

![desktop](assets/screenshots/desktop.jpg)

avionics is my complete Wayland desktop, built from scratch on [Hyprland](https://hypr.land) and [Quickshell](https://quickshell.org) (QML). Every panel, OSD, lock screen and login theme is hand-written: a vertical parallelogram bar, a rolling-dial control hub, a wallpaper-driven theme engine, an ASCII lockscreen and a circuit-board power menu. It was built for my own machine and my own needs, so expect rough edges (see [Known limitations](#known-limitations)).

Tested on: Asus TUF Gaming F15, EndeavourOS, Hyprland 0.56.2 (Lua config), Quickshell 0.3.1, 1920x1080 @ 144 Hz.

## Demo

https://github.com/user-attachments/assets/eec81157-ca9f-4e0c-9da6-1acba425089d

5-minute highlights, compressed for GitHub so small text is soft. Full-quality 17-minute walkthrough: [Google Drive](https://drive.google.com/file/d/1W4FtHvvgStj5_rTTC5iOHxLVHUuriqfO/view?usp=sharing).

## Features

| | |
|---|---|
| **Bar** | Left-side vertical bar with parallelogram modules: workspaces, live audio visualizer (cava), clock, battery, Wi-Fi/Bluetooth, notification and recording tray icons, timer indicator, hover tooltips |
| **Hub** (`SUPER+Space`) | HOME / NETWORK / BLUETOOTH deck: toggle tiles, volume and brightness rulers, rolling Wi-Fi and Bluetooth dials with pairing, connect, forget and password prompts |
| **Orrery** (`SUPER+ALT+W`) | Wallpaper picker with nine shader transitions plus a random mode and live video wallpapers. The wallpaper palette themes the shell, kitty, rofi, Thunar/GTK, VS Code, btop, fastfetch, Hyprland borders and the SDDM theme |
| **Lock screen** (`SUPER+L`) | Native Quickshell session lock: ASCII scene backgrounds, decoding clock, glyph-stream password field, escalating lockout, dissolve and shutter transitions. hyprlock stays as a fallback (`SUPER+SHIFT+L`) |
| **SDDM theme** | Matching login screen with the same glyph field and ASCII background |
| **Power controls** (`SUPER+Escape`) | Shutdown, restart, sleep and lock as IC chips that snap onto a circuit board |
| **Notifications** | Own notification daemon, toasts, history center, do-not-disturb |
| **Clipboard** (`SUPER+ALT+C`) | cliphist history with image thumbnails, pins, private mode, auto-paste |
| **Clock panel** (`SUPER+ALT+T`) | Calendar with events, alarms, timers, stopwatch, pomodoro, countdowns |
| **Screenshot** (`Print`) | Region, fullscreen and window capture with an annotation editor |
| **Screen recorder** | OBS controlled over its websocket, with recording and screen-share indicators in the bar |
| **Now bar** | Click the bar visualizer: MPRIS media panel with cover, seek, output switcher and per-app mixer |
| **Overview** (`SUPER+TAB`) | Workspace tiles, click to switch, drag a window card to another workspace |
| **Cheat sheet** (`SUPER+Z`) | Searchable list of every keybind, parsed from `hyprland.lua` |
| **OSDs** | Volume and brightness |

## Screenshots

| | |
|---|---|
| ![hub](assets/screenshots/hub-home.jpg) | ![network](assets/screenshots/hub-network.jpg) |
| ![bluetooth](assets/screenshots/hub-bluetooth.jpg) | ![orrery](assets/screenshots/orrery.jpg) |
| ![lock](assets/screenshots/lock.jpg) | ![power](assets/screenshots/power.jpg) |
| ![nowbar](assets/screenshots/nowbar.jpg) | ![mixer](assets/screenshots/nowbar-mix.jpg) |
| ![overview](assets/screenshots/overview.jpg) | ![cheatsheet](assets/screenshots/cheatsheet.jpg) |
| ![clipboard](assets/screenshots/clipboard.jpg) | ![clock](assets/screenshots/clock.jpg) |
| ![notifications](assets/screenshots/notifications.jpg) | ![editor](assets/screenshots/editor.jpg) |

## Keybinds

| Keys | Action |
|---|---|
| `SUPER+Q` / `E` / `R` | Terminal / file manager / launcher |
| `SUPER+Space` | Hub |
| `SUPER+Tab` | Workspace overview |
| `SUPER+Z` | Keybind cheat sheet |
| `SUPER+Escape` | Power controls |
| `SUPER+L` / `SUPER+SHIFT+L` | Lock / hyprlock fallback |
| `SUPER+ALT+W` | Wallpaper picker |
| `SUPER+ALT+L` | Lock and power settings |
| `SUPER+ALT+C` | Clipboard |
| `SUPER+ALT+T` | Clock and time tools |
| `SUPER+ALT+P` | Pause or resume recording |
| `Print` / `SHIFT+Print` / `ALT+Print` | Screenshot region / fullscreen / window |

## Architecture

- **Quickshell (QML)** draws everything. One shell, many panel windows, each a self-contained module in `home/.config/quickshell/modules/`.
- **Bridges** are QML singletons holding shared state (`HubBridge`, `MediaBridge`, `ClipboardBridge` ...). Controllers expose them over Quickshell IPC, so any panel is reachable with `qs ipc call <target> toggle`, which is how the keybinds work.
- **Logic lives in scripts** (`scripts/*.sh`, `*.py`): QML reads state and fires detached actions, scripts talk to `pactl`, `nmcli`, `cliphist`, OBS and Hyprland.
- **Theme tokens** live in `Theme.qml` (colors, motion durations, easing curves) and update live when `~/.config/rice/theme.json` changes. The auto-themer writes that file from the wallpaper palette.
- Hyprland's Lua config (0.55+) is driven through `hyprctl eval 'hl.dispatch(...)'`.

## Install

Arch-based systems only. **Back up your existing `~/.config/hypr` and `~/.config/quickshell` first**: the installer uses [GNU Stow](https://www.gnu.org/software/stow/) and aborts on conflicts instead of overwriting.

```sh
git clone https://github.com/Sapnoneel/avionics.git
cd avionics
less install.sh          # it is short and prints every step
./install.sh             # packages, dotfiles, venv, shaders
./install.sh --system    # also the SDDM theme and the lock PAM service (sudo)
```

Packages are listed in `packages/pacman.txt` (required) and `packages/optional.txt` (themed apps). Manual steps afterwards:

1. OBS recorder: set a websocket password in OBS (Tools, WebSocket Server Settings), then store it in `~/.config/rice/obs-password`.
2. Put wallpapers in `~/Pictures/wallpapers`.
3. Log out and back in. Quickshell starts from `hyprland.lua`.

System-level pieces (installed by `--system`): the SDDM theme in `/usr/share/sddm/themes/rice-sddm`, `/etc/sddm.conf.d/10-rice-theme.conf`, and `/etc/pam.d/rice-lock`. `system/etc/faillock.conf.example` shows the loosened lockout I use.

## Known limitations

- `install.sh` has not been run on a clean system yet, so expect to fix small things on first install. Issues and PRs are welcome.
- Built around one laptop and one monitor size (1920x1080). Other resolutions are untested.
- Arch-based only. Needs Hyprland with the Lua config (0.55+).
- The System Module (power profiles, GPU modes) is paused. Its files are kept but not loaded.
- The workspace and window logic assume a single monitor.
- Fonts: JetBrainsMono Nerd Font is required for the icons.

## What I learned

- Designing a shell as small modules around shared singleton state, with IPC as the only public surface.
- Keeping QML thin: state in scripts, QML only renders and fires actions.
- Hyprland, PipeWire, MPRIS, NetworkManager and BlueZ internals, plus a long list of Quickshell and QML gotchas.

## License

MIT, see [LICENSE](LICENSE).
