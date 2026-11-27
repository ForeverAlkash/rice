# rice

🇺🇸 [English](#english) · 🇷🇺 [Русский](#русский)

---

## English

My personal Hyprland setup. This is a **fork of [Prism](https://github.com/Jack02134x/prism-shell)** — I take its base (the quickshell shell + wallpaper-driven theming) and bend it my own way.

### Screenshots

|                                                       |                                                    |
| ----------------------------------------------------- | -------------------------------------------------- |
| ![dashboard](screenshots/dashboard.png)               | ![wallpapers](screenshots/wallpapers.png)          |
| *Dashboard: player, weather, screen time, toggles*    | *Wallpaper picker — the whole system is tinted by them* |
| ![spotify](screenshots/spotify.png)                   | ![lock](screenshots/lock.png)                      |
| *The bar over fullscreen apps*                        | *Lock screen + avatar*                             |
| ![home-edit](screenshots/home-edit.png)               | ![clock](screenshots/clock.png)                    |
| *Home tab edit mode: drag, ✕ removes, tray adds back* | *Clock panel: timer and stopwatch side by side*    |

### What I built myself

The base is Prism, but inside I added:

- **AI in the launcher** — `q <question>` goes to a local Ollama, works without any cloud
- **Update counter** — pacman updates are visible right in the drawer and on the dashboard
- **Audio output switcher** — headphones/speakers/monitor in a couple of clicks, with jack filtering
- **Notes** — a floating kitty window with a markdown file, on a hotkey
- **Warm screen** — hyprsunset with remembered state

I also **removed** what I don't use: study noise, GLava, the KDE Connect phone integration, the dashboard's Media tab.

A preview of what I tuned recently (screenshots above):

- **The Home tab is built with the mouse** — the corner stripe button toggles edit mode: drag widgets between the three columns, ✕ removes one, the "Add:" tray brings it back (calendar, battery, timers, workspaces, notes, notifications). The layout lives in config.json, empty columns keep their place. The player/sliders/stats have fixed sizes, the rest stretches.
- **The left drawer is customizable the same way** — the same diagonal corner button: drag to reorder, ✕, tray.
- **The clock** — a timer and a stopwatch.
- **Themes are JSON files** — the shell has its own theme engine: the default `prism` paints itself from the wallpaper (matugen), and any file in `quickshell/themes/` brings fixed colours, shape (square corners, borders, flat panels, card labels) and fonts, picked from dashboard → Settings → Theme. The repo ships **system24** — a verbatim port of [refact0r's system24](https://github.com/refact0r/system24) — with a separate [theme repo](https://github.com/ForeverAlkash/system24). How to write your own: [`themes/README.md`](quickshell/themes/README.md) and the [wiki](https://github.com/ForeverAlkash/rice/wiki/Themes).

I turned the theme monochrome — one primary colour instead of a rainbow of accents, the launcher and lock screen reworked. Small config bits: a fixed cliphist, Throne and Telegram on their own workspaces. My own configs on top — `hypr/hyprland.lua`, touchpad swipes as back/forward, qt6ct/GTK themes.

I don't keep a line-by-line diff from vanilla — just compare with [upstream](https://github.com/Jack02134x/prism-shell), there aren't that many divergences.

### Layout

```
hypr/        — hyprland.lua (Lua config) + scripts
quickshell/  — the shell itself (a Prism fork) + my edits
quickshell/themes/ — theme files (JSON) + fonts
matugen/     — templates: wallpaper → kitty / GTK / QT / bar
kitty/ gtk-3.0/ gtk-4.0/ qt6ct/  — app themes
cava/ btop/ fastfetch/ easyeffects/ — small stuff
screenshots/ — screenshots for this README
install.sh   — one-command install
```

### Install

Clean Arch, no DE (NixOS and other distros — below):

```bash
git clone https://github.com/ForeverAlkash/rice.git ~/rice
cd ~/rice && ./install.sh
```

The script:

1. installs the packages (Hyprland, quickshell, matugen, PipeWire, NM, kitty, hyprsunset, fonts, etc.) in one pacman transaction
2. lays the configs into `~/.config` (backs up existing ones, rewrites the author's absolute paths to your home), seeds config.json from config.example.json and the lock screen's pam file
3. pulls the wallpapers from upstream (they're heavy, I don't keep them in the repo)
4. sets up ydotool and the `input` group for swipe gestures
5. checks the optional launcher AI (ollama) and prints what to install if you want it

Login: `exec Hyprland` in `~/.zprofile`. Keybind cheat sheet — `SUPER + /`.

#### NixOS

Tested on a fork with Hyprland 0.57 + Quickshell 0.3. Link the config folders from your
clone instead of copying them — quickshell writes state into its own folder, so the link
must point at a writable path (out of the Nix store):

```nix
# inside home-manager.users.<you>
xdg.configFile = lib.genAttrs
  [ "quickshell" "matugen" "kitty" "gtk-3.0" "gtk-4.0" "qt6ct" "cava" "btop" "fastfetch" "easyeffects" ]
  (d: { source = config.lib.file.mkOutOfStoreSymlink "/home/<you>/rice/${d}"; });

# system level
security.pam.services.hyprlock-password = { };                  # the lock screen's password path
services.logind.extraConfig = "HandlePowerKey=ignore";          # power button -> shell menu
```

Hyprland, quickshell, matugen, awww, cava and the rest come from nixpkgs — the installer's
package list is the shopping list; wallpapers pull from
[upstream prism-shell](https://github.com/Jack02134x/prism-shell).

#### Other distros

From the clone root. Packages first (Debian: Hyprland 0.55+ and quickshell are only in
trixie-backports/forky/sid; matugen and awww aren't packaged — take them from their
upstreams), then:

```sh
for d in hypr quickshell matugen kitty gtk-3.0 gtk-4.0 qt6ct cava btop fastfetch easyeffects; do cp -rT "$d" ~/.config/"$d"; done
cp -t ~/.config/ libinput-gestures.conf kdeglobals dolphinrc mimeapps.list user-dirs.dirs QtProject.conf
cp quickshell/config.example.json ~/.config/quickshell/config.json
# the configs carry my home as absolute paths — point them at yours
for f in matugen/config.toml hypr/hyprland.lua gtk-3.0/bookmarks QtProject.conf; do sed -i "s|/home/[^/]*|$HOME|g" ~/.config/"$f"; done
sed -i "s|/home/[^/]*|$HOME|g" ~/.config/quickshell/config.json
printf 'auth        required    pam_unix.so\naccount     required    pam_unix.so\n' | sudo tee /etc/pam.d/hyprlock-password
```

### Credits

All the base is [Jack02134x](https://github.com/Jack02134x) and his [Prism](https://github.com/Jack02134x/prism-shell). Thanks for the work done, I just tuned it my way.

Thanks to [lithxzl04](https://github.com/lithxzl04/rice) — forked the rice, gave the installer its current shape and tested it on NixOS.

---

## Русский

Мой личный сетап Hyprland. Это **форк [Prism](https://github.com/Jack02134x/prism-shell)** — беру оттуда основу (quickshell-шелл + крашение темы от обоев), дальше всё докручено под себя.

### Скрины

|                                                          |                                             |
| -------------------------------------------------------- | ------------------------------------------- |
| ![dashboard](screenshots/dashboard.png)                  | ![wallpapers](screenshots/wallpapers.png)   |
| *Дашборд: плеер, погода, скринтайм, тумблеры*            | *Пикер обоев — от них красится вся система* |
| ![spotify](screenshots/spotify.png)                      | ![lock](screenshots/lock.png)               |
| *Бар поверх приложений*                                  | *Локскрин + аватар*                         |
| ![home-edit](screenshots/home-edit.png)                  | ![clock](screenshots/clock.png)             |
| *Edit mode Home-таба: тащи, ✕ — убрать, трей — добавить* | *Часы-панель: таймер и секундомер рядом*    |

### Что тут самодельное

Основа — Prism, но внутрь я добавил:

- **AI в лаунчере** — `q <вопрос>` уходит в локальную Ollama, работает без облака
- **Счётчик обновлений** — pacman-обновления видны прямо в шторке и на дашборде
- **Переключатель аудиовыхода** — наушники/спикеры/монитор в пару кликов, с фильтрацией джеков
- **Заметки** — плавающее окошко kitty с markdown-файлом, по хоткею
- **Тёплый экран** — hyprsunset с запоминанием состояния

А ещё **вырезал** то, чем не пользуюсь:  study noise, GLava, интеграцию с телефоном через KDE Connect, вкладку Media в дашборде.

Предпросмотр того, что докрутил недавно (скрины выше):

- **Home-таб собирается мышкой** — кнопка-полоска в углу включает edit mode: тащишь виджеты между тремя колонками, ✕ убирает, трей «Add:» возвращает (календарь, батарея, таймеры, воркспейсы, заметки, уведомления). Раскладка живёт в config.json, пустые колонки остаются на месте. Фиксированные размеры у плеера/слайдеров/статики, гибкие тянутся.
- **Левая шторка настраивается так же** — та же диагональная кнопка в углу: порядок виджетов перетаскиванием, ✕, трей.
- **Часы** — таймер и секундомер.
- **Темы — это JSON-файлы** — в шелле свой движок тем: дефолтный `prism` красится с обоев (matugen), а любой файл в `quickshell/themes/` приносит свои цвета, форму (прямые углы, рамки, плоские панели, подписи-легенды) и шрифты — выбор в дашборде → Settings → Theme. В репо лежит **system24** — дословный порт [system24 от refact0r](https://github.com/refact0r/system24), у темы отдельный [репо](https://github.com/ForeverAlkash/system24). Как писать свои — в [`themes/README.md`](quickshell/themes/README.md) и на [вики](https://github.com/ForeverAlkash/rice/wiki/Themes).

Тему перевёл в монохром — вместо радуги акцентов один primary-цвет, лаунчер и локскрин переработаны. Мелочи в конфигах: пофикшенный cliphist, Throne и Telegram на своих воркспейсах. Свои конфиги поверх — `hypr/hyprland.lua`, свайпы тачпада как back/forward, qt6ct/GTK-темы.

Подробный построчный diff от ванили я не веду — просто сравни с [upstream](https://github.com/Jack02134x/prism-shell), расхождений не так много.

### Структура

```
hypr/        — hyprland.lua (Lua-конфиг) + скрипты
quickshell/  — сам шелл (форк Prism) + мои правки
quickshell/themes/ — файлы тем (JSON) + шрифты
matugen/     — шаблоны: обои → kitty / GTK / QT / бар
kitty/ gtk-3.0/ gtk-4.0/ qt6ct/  — темы приложений
cava/ btop/ fastfetch/ easyeffects/ — мелочи
screenshots/ — скрины для этого README
install.sh   — установка одной командой
```

### Установка

Чистый Arch, без DE (NixOS и другие дистрибутивы — ниже):

```bash
git clone https://github.com/ForeverAlkash/rice.git ~/rice
cd ~/rice && ./install.sh
```

Скрипт:

1. ставит пакеты (Hyprland, quickshell, matugen, PipeWire, NM, kitty, hyprsunset, шрифты и т.д.) одним pacman-ом
2. раскладывает конфиги в `~/.config` (старые бэкапит, переписывает мои абсолютные пути под твою домашнюю), сеет config.json из config.example.json и pam для локскрина
3. докачивает обои из upstream (они тяжёлые, в репо не тяну)
4. настраивает ydotool и группу `input` для жестов
5. проверяет опциональный AI-лаунчер (ollama) и подсказывает, что поставить, если он нужен

Логин: `exec Hyprland` в `~/.zprofile`. Шпаргалка по клавишам — `SUPER + /`.

#### NixOS

Протестировано на форке с Hyprland 0.57 + Quickshell 0.3. Папки конфигов из клона лучше
линковать, а не копировать — quickshell пишет своё состояние в свою же папку, поэтому
линк должен вести на записываемый путь (вне nix-стора):

```nix
# внутри home-manager.users.<you>
xdg.configFile = lib.genAttrs
  [ "quickshell" "matugen" "kitty" "gtk-3.0" "gtk-4.0" "qt6ct" "cava" "btop" "fastfetch" "easyeffects" ]
  (d: { source = config.lib.file.mkOutOfStoreSymlink "/home/<you>/rice/${d}"; });

# системный уровень
security.pam.services.hyprlock-password = { };                  # парольный путь локскрина
services.logind.extraConfig = "HandlePowerKey=ignore";          # кнопка питания -> меню шелла
```

Hyprland, quickshell, matugen, awww, cava и остальное берутся из nixpkgs — список пакетов
установщика и есть список покупок; обои качаются из
[upstream prism-shell](https://github.com/Jack02134x/prism-shell).

#### Другие дистрибутивы

Из корня клона. Сначала пакеты (Debian: Hyprland 0.55+ и quickshell есть только в
trixie-backports/forky/sid; matugen и awww не запакованы — брать из их upstream), потом:

```sh
for d in hypr quickshell matugen kitty gtk-3.0 gtk-4.0 qt6ct cava btop fastfetch easyeffects; do cp -rT "$d" ~/.config/"$d"; done
cp -t ~/.config/ libinput-gestures.conf kdeglobals dolphinrc mimeapps.list user-dirs.dirs QtProject.conf
cp quickshell/config.example.json ~/.config/quickshell/config.json
# в конфигах захардкожен мой домашний путь — перепиши на свой
for f in matugen/config.toml hypr/hyprland.lua gtk-3.0/bookmarks QtProject.conf; do sed -i "s|/home/[^/]*|$HOME|g" ~/.config/"$f"; done
sed -i "s|/home/[^/]*|$HOME|g" ~/.config/quickshell/config.json
printf 'auth        required    pam_unix.so\naccount     required    pam_unix.so\n' | sudo tee /etc/pam.d/hyprlock-password
```

### Благодарности

Вся база — [Jack02134x](https://github.com/Jack02134x) и его [Prism](https://github.com/Jack02134x/prism-shell). Спасибо за проделанную работу, я лишь докрутил под себя.

Отдельное спасибо [lithxzl04](https://github.com/lithxzl04/rice) — форкнул рис, придал установщику нынешний вид и проверил его на NixOS.
