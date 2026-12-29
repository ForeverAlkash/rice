# Changelog

All notable changes to the rice. Releases are tagged — see
[GitHub releases](https://github.com/ForeverAlkash/rice/releases).

## v1.0.1 — 2026-12-29

### Changed

- **hyprsnow rewritten in QML** — the external Rust overlay is gone
  (`hyprsnow` binary, `HyprSnow.qml`, `hyprsnow.lua` dropped). Snow now
  lives inside quickshell as a full port of the shellhyprsnow physics:
  pixel-kernel deposits, wind gusts, melt, slump, avalanches when a ledge
  moves out from under its bank, and a cursor that pushes flakes and
  shovels the banks into flying clumps
- **Snow in the bar**: flakes drift down the strip and pile into smooth
  banks on the pills (one curved Shape per pill, edges chamfered off at
  the pill's ends); a fullscreen click-through overlay piles a bank along
  the screen floor behind the windows
- The snow toggle is a full stop/start with a gradual ramp-in; banks grow
  on wall-clock time, so compositor jank no longer slows them down
- `qs ipc call snow enable|disable|toggle|status`; the debug mode (HUD,
  probes, fast-forward, `debug`/`poke` IPC) shipped with the old workflow
  and was removed

### Seasonal

- Still scheduled for removal/hiding by **2027-03-01** (issue #4)

## v1.0.0 — 2026-12-28

First tagged release: the rice as it stands after the autumn/winter pass.

### Added

- **JSON theme engine** (`common/Themes.qml`): live switching, per-theme fonts
  and matugen, install/uninstall by URL; five looks — prism, aquablue,
  system24, midnight, catppuccin-mocha
- **Accents everywhere**: GTK (libadwaita CSS variables + adw-gtk-theme),
  Papirus folder recolour, spicetify and BetterDiscord all follow the shell
  accent on theme and wallpaper changes
- **Scrolling layout** (native in Hyprland 0.57): column width binds,
  SUPER+J/K promote/consume
- **Auto game mode**: a fullscreen app flattens decorations, mutes
  notifications, and hands them back when it closes
- **BT battery badge** in the bar
- **Seasonal hyprsnow overlay** — remove or hide by 2027-03-01 (issue #4);
  Settings toggle, `snow` IPC
- **Thunar Convert menu**: right-click → mp3/mp4/webm/gif/png/pdf/… — ffmpeg
  batch, output next to the original, gif works on video
- **Installer**: one pacman transaction, optional spicetify and BetterDiscord
  blocks, hyprbars built against the installed Hyprland, the `prism` command
- **update.sh**: refresh an installed rice without touching personal
  binds/rules (hyprland.lua is never copied)

### Changed

- window decorations self-heal after any config reload
- shipped mimeapps defaults: text/plain → mousepad, code files → code-oss
- issues closed: #1 (system24 dim sync), #2 (themes table), #3 (SUPER+J/K)
