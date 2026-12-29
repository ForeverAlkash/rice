# rice

> ❄️ **New Year vibes** — seasonal snowfall is live in the bar: flakes drift down the strip and pile up on the pills. Toggle it in Settings (*Enable hyprsnow*) or `qs ipc call snow toggle`.

![shell](https://img.shields.io/badge/shell-Quickshell_0.3-7c5cd6) ![wm](https://img.shields.io/badge/wm-Hyprland_0.55%2B-1793d1) ![themes](https://img.shields.io/badge/themes-5_looks-cba6f7) ![os](https://img.shields.io/badge/os-Arch_·_NixOS-de3d5f) ![installer](https://img.shields.io/badge/installer-multi--distro-40a02b) ![built by](https://img.shields.io/badge/built_by-ZCode-94e2d5)

The plan was the usual: grab [Prism](https://github.com/Jack02134x/prism-shell) — a Hyprland + Quickshell shell for Arch — tweak it to taste and call it a day. The tweaks kept coming until it was easier to call it a fork. Prism's skeleton stays — bar with islands, drawers, launcher, lock screen — but it's rebuilt around three ideas:

1. **Themes are data.** A JSON theme engine with live switching; five looks ship, more install by URL.
2. **Layout is a build.** The dashboard and drawer assemble with the mouse and persist in `config.json`.
3. **The installer is honest.** Arch in one transaction, every other distro documented, nothing hardcoded to one home directory.

![dashboard](screenshots/dashboard.png)

---

## Theme it

Five looks ship; the picker lives in dashboard → Settings → Theme.

| Theme | Body | Source |
|---|---|---|
| **prism** (default) | your wallpaper's palette via matugen, WCAG-safe text | generated live |
| **system24** | square, 2px borders, DM Mono, flat TUI panels; the accent takes the wallpaper's dominant colour via matugen | [repo](https://github.com/ForeverAlkash/system24) · refact0r's palette |
| **midnight** | deep glass, compositor blur, big radii, blue outlines, Figtree | [repo](https://github.com/ForeverAlkash/midnight) · refact0r's palette |
| **catppuccin-mocha** | flat opaque pastel, lavender→blue→mauve gradient | [repo](https://github.com/ForeverAlkash/catppuccin-mocha) · Catppuccin |
| **aquablue** | cold understated glass: blue-grey, blurred, quiet accent | ships with the repo |

| prism | system24 |
|---|---|
| ![prism](screenshots/dashboard.png) | ![system24](https://raw.githubusercontent.com/ForeverAlkash/system24/main/screenshots/hometab.png) |

| midnight | catppuccin-mocha |
|---|---|
| ![midnight](https://raw.githubusercontent.com/ForeverAlkash/midnight/main/screenshots/hometab.png) | ![mocha](https://raw.githubusercontent.com/ForeverAlkash/catppuccin-mocha/main/screenshots/hometab.png) |

| aquablue |
|---|
| ![aquablue](screenshots/dashboard-aquablue.png) |

```bash
prism theme install https://raw.githubusercontent.com/ForeverAlkash/midnight/main/midnight.json
```

> [!TIP]
> The install command fetches the theme's fonts along with it, and re-running the same URL updates an installed theme. The full list of installable looks is on the [theme list](https://github.com/ForeverAlkash/rice/wiki/Theme-list).

One JSON per theme: palette, token map, shape knobs (radii, borders, opacity, glow, blur, flat, labels), fonts. A theme may carry its own matugen templates too (`themes/<name>/matugen/`): system24 keeps its palette fixed and takes only its accent from the wallpaper. Switching is live. The engine is `common/Themes.qml`; the format is on the [wiki](https://github.com/ForeverAlkash/rice/wiki/Themes).

## Make it yours

**The Home tab.** The corner ribbon opens edit mode: drag widgets between three columns, ✕ removes, the tray restores. Thirteen types — toggles, sliders, player, screen time, weather, ministats, calendar, battery, timers, workspaces, notes, notifications, clock. That's the whole catalogue — everything that came to mind, so think up new ones yourself. The layout persists in `config.json`; empty columns keep their slots; cards fill leftover height.

![edit mode](screenshots/home-edit.png)

**The left drawer.** The same ribbon, the same drag/✕/tray, one column.

**Everything else** lives in `config.json` and the Settings tab: app names, weather place, drawer behaviour, idle policy, hot corner, bar density.

## Daily driving

- **Launcher** — apps, calculator, clipboard, emoji, and `q <question>` answered by a local Ollama
- **Island** — media with a spectrum, track peek, CPU/RAM/temp rings
- **Clock** — timer and stopwatch in a panel under the bar; mini pill when collapsed; rings via notifications
- **Drawer** — volume/mic/brightness, toggles, player, screen time, weather
- **Notifications** — island peeks with actions; a notification daemon built in
- **Power button** — opens the shell's power menu (logind told to ignore the key)
- **Warm screen** — hyprsunset with a remembered state
- **Screen time** — per-app usage for today
- **Convert menu** — right-click files in Thunar → Convert → mp3/mp4/mkv/webm/gif/png/pdf/… (ffmpeg batch; the output lands next to the original)

| | |
|---|---|
| ![clock](screenshots/clock.png) | ![power menu](screenshots/power.png) |
| ![wallpapers](screenshots/wallpapers.png) | ![lock](screenshots/lock.png) |

Clock · power menu · wallpaper picker · lock screen

## What changed from Prism

| Prism | This fork |
|---|---|
| One look: wallpaper palette via matugen | JSON theme engine, five looks, install/uninstall by URL |
| Fixed dashboard cards | Home tab + drawer assembled in edit mode, 13 widget types |
| Floating clock window | Panel under the bar + mini pill + notification rings |
| Arch-only installer, author's paths | Multi-distro installer, backups, example config, no hardcoded homes |
| — | AI launcher, update counter, output switcher, weather place, warm screen, notes |
| — | WCAG contrast fixes, 20 fps ambient, 30 fps cava |
| `qs ipc call <target> <fn>` | `prism <target> <fn>` — same power, shorter |
| Ships menu toggles for study noise and GLava, KDE Connect, Media tab | Removed — the buttons, not GLava itself |

## Under the hood

```
hypr/        — hyprland.lua (Lua) + prism binds
quickshell/  — the shell (Prism fork) + common/Themes.qml engine
quickshell/themes/ — theme files (JSON) + fonts + each theme's matugen templates
kitty/ gtk-3.0/ gtk-4.0/ qt6ct/ — app themes
install.sh   — the installer
```

The wiki: [Themes](https://github.com/ForeverAlkash/rice/wiki/Themes) (format + tokens) · [Theme list](https://github.com/ForeverAlkash/rice/wiki/Theme-list) · [IPC](https://github.com/ForeverAlkash/rice/wiki/IPC) (every `qs ipc call`).

## Try it

> [!WARNING]
> The installer replaces configs in `~/.config` (the old ones are kept as `.bak-<timestamp>`) and writes to `/etc` (PAM, logind). Make your own backup too.

### Arch

```bash
git clone https://github.com/ForeverAlkash/rice.git ~/rice
cd ~/rice && ./install.sh
```

The script installs everything in one pacman transaction (skipping what's already there), copies the configs into `~/.config` with timestamped backups, rewrites the author's absolute paths, seeds `config.json` from `config.example.json`, adds the PAM file for the lock screen and the logind drop-in for the power button, pulls wallpapers from upstream Prism, sets up ydotool gestures, builds the [hyprbars](https://github.com/hyprwm/hyprland-plugins) plugin (the window title bars system24 uses), and ships the **`prism` command** to `~/.local/bin` — a thin wrapper over the shell's IPC (`prism theme use midnight`, `prism dashboard tab home`…).

> [!IMPORTANT]
> It needs sudo for pacman and for the files it writes into `/etc` — it will ask for your password. The power-button drop-in takes effect after `systemctl kill -s HUP systemd-logind` (the script does it).

Login: `exec Hyprland` in `~/.zprofile`. Cheat sheet: `SUPER + /`.

### NixOS (tested by [a fork](https://github.com/lithxzl04/rice))

> [!NOTE]
> libinput-gestures is not in nixpkgs — the touchpad swipes are the only piece you'll have to replace. Themes install by URL like everywhere else.

Most of the installer's package list is in nixpkgs (hyprland, quickshell, matugen, awww, cava, kitty, thunar, fonts). Link the config folders from your clone instead of copying them — quickshell writes state into its own folder, so the link must point to a writable path, not into the Nix store:

```nix
# inside home-manager.users.<you>
xdg.configFile = lib.genAttrs
  [ "hypr" "quickshell" "kitty" "gtk-3.0" "gtk-4.0" "qt6ct" "cava" "btop" "fastfetch" "easyeffects" ]
  (d: { source = config.lib.file.mkOutOfStoreSymlink "/home/<you>/rice/${d}"; });

# system level
security.pam.services.hyprlock-password = { };                  # the lock screen's password path
services.logind.extraConfig = "HandlePowerKey=ignore";          # the power button -> shell menu
qt = { enable = true; platformTheme = "qt5ct"; };               # puts qt6ct on the plugin path
environment.pathsToLink = [ "/share/color-schemes" ];
```

Wallpapers pull from [upstream Prism](https://github.com/Jack02134x/prism-shell).

### Debian & other distros

> [!NOTE]
> Debian: Hyprland 0.55+ and quickshell are only in trixie-backports, forky and sid; matugen and awww aren't packaged — take those two from their upstream projects. The rest of the installer's list exists as normal packages.

From the clone root, then:

```sh
for d in hypr quickshell kitty gtk-3.0 gtk-4.0 qt6ct cava btop fastfetch easyeffects; do cp -rT "$d" ~/.config/"$d"; done
cp -t ~/.config/ libinput-gestures.conf kdeglobals dolphinrc mimeapps.list user-dirs.dirs QtProject.conf
cp quickshell/config.example.json ~/.config/quickshell/config.json
# the configs carry the author's home as absolute paths — point them at yours
for f in hypr/hyprland.lua gtk-3.0/bookmarks QtProject.conf quickshell/themes/*/matugen/config.toml; do sed -i "s|/home/[^/]*|$HOME|g" ~/.config/"$f"; done
sed -i "s|/home/[^/]*|$HOME|g" ~/.config/quickshell/config.json
printf 'auth        required    pam_unix.so\naccount     required    pam_unix.so\n' | sudo tee /etc/pam.d/hyprlock-password
sudo mkdir -p /etc/systemd/logind.conf.d
printf '[Login]\nHandlePowerKey=ignore\n' | sudo tee /etc/systemd/logind.conf.d/rice-power.conf >/dev/null
git clone --depth 1 https://github.com/Jack02134x/prism-shell.git /tmp/prism && mkdir -p ~/.config/quickshell/wallpapers && cp -r /tmp/prism/wallpapers/. ~/.config/quickshell/wallpapers/
```

Then log in to Hyprland again — the shell starts at login, not on a config reload.

## Credits

- [Jack02134x](https://github.com/Jack02134x) — [Prism](https://github.com/Jack02134x/prism-shell), the base
- [refact0r](https://github.com/refact0r/system24) — system24 palette (MIT); [Catppuccin](https://github.com/catppuccin/catppuccin) — Mocha; [Figtree](https://fonts.google.com/specimen/Figtree) — midnight's font (OFL)
- [lithxzl04](https://github.com/lithxzl04/rice) — installer shape and NixOS tests
