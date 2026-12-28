# Changelog

All notable changes to the rice. Releases are tagged — see
[GitHub releases](https://github.com/ForeverAlkash/rice/releases).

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
