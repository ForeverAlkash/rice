#!/usr/bin/env bash
# rice installer: Hyprland + Prism (Quickshell) + the configs in this repo.
#
#   git clone https://github.com/ForeverAlkash/rice.git rice && cd rice && ./install.sh
#
# What it does:
#   1. checks: not root, which distro
#   2. on Arch (pacman): one pacman transaction with Hyprland, Quickshell, matugen,
#      PipeWire, NetworkManager, kitty, thunar, fonts, icons, easyeffects, gestures;
#      on other distros nothing is installed — the package list is in README
#   3. copies the configs from this repo into ~/.config (existing ones are backed up),
#      rewrites the author's absolute paths to your home, seeds config.json from
#      config.example.json, adds the pam file for the lock screen and the logind
#      drop-in for the power button (NixOS: printed as declarative options instead)
#   4. downloads wallpapers from upstream prism-shell if they are missing
#   5. ydotool daemon + input group for touchpad swipe gestures
#   6. checks the optional launcher AI (ollama) and prints how to enable it
#   7. builds the hyprbars plugin (window title bars for system24) on Arch
#
# Run it without sudo; it asks for your password when it needs it.
# NixOS and other distros: see README ("NixOS" / "Other distros") for the manual route.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
STAMP="$(date +%Y%m%d-%H%M%S)"

C_G='\033[32m' C_Y='\033[33m' C_R='\033[31m' C_0='\033[0m'
ok()   { printf "${C_G} ✔${C_0} %s\n" "$*"; }
warn() { printf "${C_Y} !${C_0} %s\n" "$*"; }
die()  { printf "${C_R} ✘${C_0} %s\n" "$*"; exit 1; }

(( EUID )) || die "do not run this as root"

ID="unknown"; . /etc/os-release 2>/dev/null && ID="${ID:-unknown}"
ARCH=0;    command -v pacman >/dev/null    && ARCH=1
SYSTEMD=0; command -v systemctl >/dev/null && SYSTEMD=1
NIXOS=0;   [[ $ID == nixos ]]              && NIXOS=1

# ---------------------------------------------------------------- packages --
PKGS=(
    # desktop
    hyprland xdg-desktop-portal-hyprland xdg-desktop-portal-gtk hyprpolkitagent polkit
    qt5-wayland qt6-wayland xdg-user-dirs xdg-utils
    pipewire wireplumber pipewire-alsa pipewire-pulse
    networkmanager bluez bluez-utils upower
    kitty thunar gvfs tumbler pavucontrol unzip
    # shell (Prism)
    quickshell qt6-svg qt6-imageformats
    matugen awww cava
    wl-clipboard cliphist grim slurp wf-recorder hyprpicker
    brightnessctl playerctl imagemagick ffmpeg ffmpegthumbnailer
    hyprlock hyprsunset libnotify curl git python
    # looks
    ttf-nerd-fonts-symbols ttf-jetbrains-mono-nerd ttf-roboto adwaita-fonts
    noto-fonts noto-fonts-emoji noto-fonts-cjk
    breeze-icons papirus-icon-theme adw-gtk-theme
    # mine
    qt6ct easyeffects btop fastfetch mpv imageviewer
    libinput-gestures ydotool
)
if (( ARCH )); then
    missing=()
    for p in "${PKGS[@]}"; do pacman -Q "$p" &>/dev/null || missing+=("$p"); done
    if ((${#missing[@]})); then
        echo "installing: ${missing[*]}"
        sudo pacman -S --needed --noconfirm "${missing[@]}"
    else
        ok "all packages are already installed"
    fi
else
    warn "$ID: skipping pacman — install this list yourself (README, \"Other distros\"); continuing with configs"
fi

# ---------------------------------------------------------------- configs ---
# copy each tracked dir/file into ~/.config, backing up what is already there
copy() { # $1 = relative path in repo
    local src="$HERE/$1" dst="$CFG/$1"
    [[ -e $src ]] || { warn "$1 is not in the repo, skipping"; return; }
    if [[ -e $dst && ! -L $dst ]]; then
        mv "$dst" "$dst.bak-$STAMP"
        warn "backup: $1 -> $1.bak-$STAMP"
    fi
    mkdir -p "$(dirname "$dst")"
    cp -r "$src" "$dst"
    ok "$1"
}
for d in hypr quickshell kitty gtk-3.0 gtk-4.0 qt6ct cava btop fastfetch easyeffects Thunar; do copy "$d"; done
for f in libinput-gestures.conf kdeglobals dolphinrc mimeapps.list user-dirs.dirs QtProject.conf; do copy "$f"; done

# ------------------------------------------------------------------ paths ----
# some configs carry the author's home as absolute paths — point them at yours
for f in hypr/hyprland.lua gtk-3.0/bookmarks QtProject.conf Thunar/uca.xml quickshell/themes/prism/matugen/config.toml; do
    [[ -f $CFG/$f ]] && sed -i "s|/home/[^/]*|$HOME|g" "$CFG/$f"
done
# any theme may bring its own matugen config (themes/<name>/matugen/)
for f in "$CFG"/quickshell/themes/*/matugen/config.toml; do
    [[ -f $f ]] && sed -i "s|/home/[^/]*|$HOME|g" "$f"
done
ok "home paths -> $HOME (matugen, hyprland.lua, bookmarks, QtProject.conf)"

# ------------------------------------------------------------- config.json --
# config.json is gitignored, so a fresh clone ships without one; the committed
# example seeds it (the same home-path rewrite applies)
if [[ ! -f $CFG/quickshell/config.json ]]; then
    sed "s|/home/[^/]*|$HOME|g" "$HERE/quickshell/config.example.json" > "$CFG/quickshell/config.json"
    ok "config.json (from config.example.json)"
fi

# image viewer: dark style by default (the "System" pick can't be detected
# under Hyprland, and the viewer falls back to light)
IVCONF="$CFG/AlienCowEatCake/Image Viewer.conf"
if [[ -f $IVCONF ]] && ! grep -q "^Theme=" "$IVCONF"; then
    sed -i '/^\[General\]$/a Theme=HEXARRAY:4461726b' "$IVCONF"
    ok "image viewer: dark theme"
fi

# icon theme in gsettings: GTK3 reads this source in preference to
# gtk-3.0/settings.ini, and its stock value (Adwaita) would hide Papirus
if command -v gsettings >/dev/null && [[ $(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null) != "'Papirus-Dark'" ]]; then
    gsettings set org.gnome.desktop.interface icon-theme "Papirus-Dark"
    ok "icon theme -> Papirus-Dark (gsettings)"
fi
command -v firefox >/dev/null || warn "config.json uses firefox as the browser; change apps.browser if you use another"

# ------------------------------------------------- media apps theming (opt) --
# Spotify and Discord take the shell's accent: spicetify with the system24
# theme (the shell engine recolours its accent fields on theme/wallpaper
# changes) and BetterDiscord with refact0r's system24 theme (the engine patches
# its accent variables). Both blocks are skipped when the app is missing.
if command -v spotify >/dev/null 2>&1 || [[ -d /opt/spotify ]]; then
    if ! command -v spicetify >/dev/null 2>&1; then
        curl -fsSL https://raw.githubusercontent.com/spicetify/cli/master/install.sh | sh
    fi
    SPT="$CFG/spicetify/Themes/system24"
    mkdir -p "$SPT"
    base=https://raw.githubusercontent.com/OkilSaber/system24-spicetify/main
    for f in color.ini user.css theme.js manifest.json; do
        curl -fsSL --max-time 60 "$base/$f" -o "$SPT/$f"
    done
    if [[ -f $CFG/spicetify/config-xpui.ini ]]; then
        sed -i 's/^current_theme.*/current_theme          = system24/' "$CFG/spicetify/config-xpui.ini"
        sed -i 's/^color_scheme.*/color_scheme           =/' "$CFG/spicetify/config-xpui.ini"
    fi
    spicetify backup >/dev/null 2>&1
    spicetify apply >/dev/null 2>&1
    ok "spicetify: system24 theme (accent follows the shell)"
else
    warn "spotify not found — spicetify theming skipped"
fi

if [[ -d $CFG/discord ]]; then
    if [[ ! -f $CFG/BetterDiscord/data/betterdiscord.asar ]]; then
        appdir=$(find "$CFG/discord" -maxdepth 1 -type d -name "app-*" 2>/dev/null | sort -V | tail -1)
        coreapp=$(find "$appdir/modules" -type d -path "*discord_desktop_core*/core/app" 2>/dev/null | head -1)
        if [[ -n $coreapp && -f $coreapp/index.js ]] && ! grep -q betterdiscord "$coreapp/index.js"; then
            mkdir -p "$CFG/BetterDiscord/data" "$CFG/BetterDiscord/themes"
            curl -fsSL --max-time 120 -o "$CFG/BetterDiscord/data/betterdiscord.asar" \
                https://github.com/BetterDiscord/BetterDiscord/releases/latest/download/betterdiscord.asar
            printf 'require("%s/data/betterdiscord.asar/main.js");\n' "$CFG/BetterDiscord" >> "$coreapp/index.js"
            curl -fsSL --max-time 60 -o "$CFG/BetterDiscord/themes/system24.theme.css" \
                https://raw.githubusercontent.com/refact0r/system24/master/theme/system24.theme.css
            ok "BetterDiscord injected (system24 theme, accents follow the shell)"
        else
            warn "BetterDiscord: could not locate the Discord core app to inject"
        fi
    fi
fi
command -v firefox >/dev/null || warn "config.json uses firefox as the browser; change apps.browser if you use another"

# ------------------------------------------------------------- ai launcher --
# the launcher's `q <question>` goes to a local ollama — optional, nothing is
# forced; tell the user what to do if they want it
MODEL="$(python3 -c "import json;print(json.load(open('$CFG/quickshell/config.json'))['ai']['model'])" 2>/dev/null || echo "codeqwen:7b")"
if ! command -v ollama >/dev/null; then
    warn "launcher AI wants ollama — install it your distro's way, then: systemctl --user enable --now ollama && ollama pull $MODEL"
elif ! systemctl --user is-active --quiet ollama 2>/dev/null; then
    warn "ollama is installed but the service is off: systemctl --user enable --now ollama (then: ollama pull $MODEL)"
elif ! ollama list 2>/dev/null | grep -q "^$MODEL"; then
    warn "ollama model is missing: ollama pull $MODEL"
else
    ok "launcher AI ready (ollama, $MODEL)"
fi

# -------------------------------------------------------------------- pam ----
# the lock screen's password path uses its own pam config; the hyprlock
# package ships one for hyprlock but not for hyprlock-password. On NixOS /etc
# is declarative — print the option instead of writing the file.
if (( NIXOS )); then
    warn "NixOS: declare the lock screen's pam — security.pam.services.hyprlock-password = { }; (README, \"NixOS\")"
elif (( SYSTEMD )) && [[ ! -f /etc/pam.d/hyprlock-password ]]; then
    sudo tee /etc/pam.d/hyprlock-password >/dev/null <<'PAM'
# password-only auth for the Prism lock screen
auth        required    pam_unix.so
account     required    pam_unix.so
PAM
    ok "pam: /etc/pam.d/hyprlock-password"
fi

# ------------------------------------------------------------- power button --
# the shell binds XF86PowerOff to the power menu; logind must leave the key
# alone for that to work (a long press is still a hardware force-off)
if (( NIXOS )); then
    warn "NixOS: give the button to the shell — services.logind.extraConfig = \"HandlePowerKey=ignore\"; (README, \"NixOS\")"
elif (( SYSTEMD )); then
    sudo mkdir -p /etc/systemd/logind.conf.d
    printf '[Login]\n# rice: the power button opens the shell power menu (bound in prism-binds.lua)\nHandlePowerKey=ignore\n' \
        | sudo tee /etc/systemd/logind.conf.d/rice-power.conf >/dev/null
    systemctl kill -s HUP systemd-logind 2>/dev/null || true
    ok "power button: logind ignores it, the shell opens the power menu"
fi

# ---------------------------------------------------------------- wallpaper --
# the repo doesn't track wallpapers (heavy); upstream prism-shell carries them
if [[ ! -d $CFG/quickshell/wallpapers || -z $(ls -A "$CFG/quickshell/wallpapers" 2>/dev/null) ]]; then
    if command -v git >/dev/null; then
        echo "downloading wallpapers from prism-shell…"
        tmp="$(mktemp -d)"
        git clone --depth 1 https://github.com/Jack02134x/prism-shell.git "$tmp/prism"
        mkdir -p "$CFG/quickshell/wallpapers"
        cp -r "$tmp/prism/wallpapers/." "$CFG/quickshell/wallpapers/" 2>/dev/null || true
        rm -rf "$tmp"
        ok "wallpapers -> $CFG/quickshell/wallpapers"
    else
        warn "no git — grab wallpapers from github.com/Jack02134x/prism-shell into $CFG/quickshell/wallpapers"
    fi
fi

# ---------------------------------------------------------------- gestures --
# touchpad swipes become mouse4/5 (back/forward) via libinput-gestures + ydotool
if (( SYSTEMD )); then
    getent group input >/dev/null || sudo groupadd input
    sudo gpasswd -a "$USER" input 2>/dev/null || true
    sudo systemctl enable --now ydotool 2>/dev/null || true
    ok "gestures: user joined input, ydotool is up (re-login applies the group)"
else
    warn "gestures need systemd — set up libinput-gestures + ydotool manually"
fi

xdg-user-dirs-update >/dev/null 2>&1 || true

# the prism command: a thin wrapper over `qs ipc call` in ~/.local/bin
install -Dm755 "$HERE/scripts/prism" "$HOME/.local/bin/prism"
# and the ffmpeg helper behind the Thunar right-click Convert menu
install -Dm755 "$HERE/scripts/convert-menu.sh" "$HOME/.local/bin/convert-menu.sh"
case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.zprofile"
       warn "~/.local/bin was not on PATH — appended to ~/.zprofile (re-login applies)" ;;
esac
ok "prism command -> ~/.local/bin (prism theme use midnight, prism dashboard tab home, ...)"
ok "convert-menu -> ~/.local/bin (Thunar right-click -> Convert; needs ffmpeg, img2pdf optional for pdf)"

# ---------------------------------------------------------------- hyprbars ----
# window title bars for the themes that use them (system24): the hyprbars
# plugin, built against the installed Hyprland. A theme without it still
# works, just without the bars — so a failure here only warns.
HLVER="$(pacman -Q hyprland 2>/dev/null | cut -d' ' -f2 | cut -d. -f1,2)"
if (( ARCH )) && [[ -n $HLVER ]]; then
    command -v cmake >/dev/null || sudo pacman -S --needed --noconfirm cmake >/dev/null 2>&1
    if command -v cmake >/dev/null; then
        # built aside and swapped in only when it succeeded, so a working
        # plugin from an earlier install survives a failed rebuild
        PLUGDIR="$HOME/.local/src/hyprland-plugins"
        NEW="$(mktemp -d)"
        if git clone --quiet --depth 1 --branch "v$HLVER.0" https://github.com/hyprwm/hyprland-plugins "$NEW/src" 2>/dev/null \
            && cmake -S "$NEW/src" -B "$NEW/src/build" -DCMAKE_BUILD_TYPE=Release >/dev/null 2>&1 \
            && cmake --build "$NEW/src/build" --target hyprbars -j"$(nproc)" >/dev/null 2>&1 \
            && [[ -f $NEW/src/build/hyprbars/libhyprbars.so ]]; then
            rm -rf "$PLUGDIR"
            mkdir -p "$(dirname "$PLUGDIR")"
            mv "$NEW/src" "$PLUGDIR"
            ok "hyprbars built for Hyprland $HLVER -> $PLUGDIR/build (loaded at login)"
        else
            warn "hyprbars didn't build (no v$HLVER.0 plugin tag or missing headers) — system24 will run without title bars"
        fi
        rm -rf "$NEW"
    else
        warn "no cmake — skipping hyprbars (system24 will run without title bars)"
    fi
else
    warn "hyprbars: build it yourself from github.com/hyprwm/hyprland-plugins against your Hyprland — system24 will run without title bars"
fi

echo
ok "done. Log in to Hyprland: add 'exec Hyprland' to ~/.zprofile if it is not there yet."
echo   "    keybind cheat sheet — SUPER + /  (also on the bar as the Cheatsheet module)"
echo   "    themes: dashboard → Settings → Theme; system24 ships with the repo, more on the wiki"
echo   "    extra themes: qs ipc call theme install <url>  — the list is on the wiki"
