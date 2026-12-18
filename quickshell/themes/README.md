# Theme files

A theme is a folder in `themes/`:

```
themes/
  prism/            — the built-in wallpaper palette theme
    matugen/          — its matugen config + templates (runs on wallpaper switch)
  system24/
    system24.json     — the theme definition
    matugen/          — its matugen config + templates, and the wallpaper's dominant colour
    fonts/            — fonts the theme ships (loaded at startup)
  midnight/
    midnight.json
    fonts/
```

Flat files (`themes/<name>.json`) work too — that's what
`prism theme install <url>` downloads. Folder themes install by cloning into
`themes/<name>/`. Pick a theme with the Theme row in dashboard → Settings
(writes `user.theme` in `config.json`), or `qs ipc call theme use <name>`.

`"prism"` (the default) is no file at all — the wallpaper palette that matugen
writes. A theme file instead brings fixed colours: nothing depends on the
wallpaper, switching wallpapers does not recolour the shell (one exception,
`accentFromWallpaper` below). A broken or missing file falls back to the
wallpaper palette with a warning in `qs log`.

## Format

```jsonc
{
    "colors": { ... },     // named colours, any format below
    "map":     { ... },    // shell token -> a name from colors (or a colour)
    "accents": [ ... ],    // spectrum behind Theme.accent(n), in order
    "font":    { "text": "...", "display": "...", "mono": "..." },
    "fonts":   [ "fonts/SomeFont-Regular.ttf", ... ],  // shipped files, relative to themes/
    "shape":   { "rounding": 8, "border": 1, "flat": false, "labels": false },
    "accentFromWallpaper": true,   // optional: the accent follows the wallpaper, see below
    "metrics": { ... },    // optional layout overrides, px numbers
    "hyprland": { ... }    // optional window decorations, see below
}
```

Colour values — `#rgb`/`#rrggbb[aa]`, `oklch(L% C H [/ A])`, `hsl(H S% L%[, A])`
or `var(--other-name)` chains into `colors`. Everything is converted verbatim:
no recomputation, no contrast fixes (those are a prism-only thing).

`shape` keys:

- `rounding` — a **multiplier** on every radius (`0` = square everywhere,
  `1.4` = rounder than prism; progress rings stay round)
- `border` — px weight of card/panel borders
- `flat` — `true` makes surfaces opaque and hides glow borders/aurora
- `alpha` — surface glassiness multiplier (prism = 1; `0.62` = deep glass,
  the wallpaper bleeds through)
- `glow` — glow-border intensity multiplier (prism = 1; `1.5` = brighter
  spectrum halo)
- `labels` — `true` draws the fieldset-style labels on dashboard cards and
  drawer sections

The shipped themes are three different bodies: prism = glassy translucent with
glow, midnight = deep blue glass with blue outlines and big radii, mocha = flat
opaque pastel, system24 = square flat TUI.

`map` tokens are the roles Theme.qml consumes: surfaces (`surface`,
`surfaceContainer`, …), text (`fg`, `fgDim`, …), accent (`primary`, `grad1/2/3`),
status (`ok`, `warn`, `danger`) and borders (`border`, `borderHover`,
`borderWidth` comes from `shape.border`). Look at `system24.json` for a complete
example — it ports refact0r's system24 palette verbatim.

### hyprland — window decorations

A theme may restyle Hyprland itself: a top-level `hyprland` object with any
config keys (Hyprland 0.55+ paths) plus `"hyprlandEval"` — raw Lua strings for
things the keys can't say (layerrules, window rules):

```json
"hyprland": {
    "decoration:rounding": 14,
    "general:border_size": 1,
    "general:col.active_border": "rgba(46aec5ff) rgba(58bed5ff) 45deg",
    "general:col.inactive_border": "rgba(16181dff)",
    "decoration:shadow:enabled": false,
    "plugin:hyprbars:bar_height": 22,
    "plugin:hyprbars:bar_text_font": "DM Mono",
    "plugin:hyprbars:col.text": "rgba(b589d6ff)"
}
```

Values may also be a list (`[14, "rgba(46aec5ff)"]`-style objects work too —
anything JSON). Keys the theme leaves out stay as the user's own config has
them; switching back to `prism` reloads that config and reapplies the
palette-derived borders.

The `plugin:hyprbars:*` keys style the title bars of the
[hyprbars](https://github.com/hyprwm/hyprland-plugins) plugin when it is
loaded; a theme that sets any of them turns the bars on, the others turn them
off. Without the plugin these keys are skipped and the theme keeps working.

**prism's own profile**: the wallpaper palette owns the borders
(`primary + tertiary` active, `surface + outline` inactive) — they refresh on
every wallpaper switch. With a theme active, wallpapers leave Hyprland alone —
except the `token:` values of an `accentFromWallpaper` theme, which follow the
new accent.

### accentFromWallpaper — a fixed theme with a living accent

`"accentFromWallpaper": true` keeps everything fixed except the main accent. On
every wallpaper switch the theme's matugen (next section) runs as usual and
writes the wallpaper's dominant colour into the palette as `source_color`; the
engine then rebuilds the theme's `accent-1..5` ladder after it. The hue comes
from the wallpaper, the lightness steps stay the theme's own, and the colour is
at least as vivid as the theme's accent.

matugen ranks a wallpaper's colours, most dominant first — and the first one is
often a near-black or a grey. The ladder takes the first that is clearly neither
(grey: OKLCH chroma under 0.06, black: lightness under 0.30); when the dominant
one doesn't qualify, the shell asks matugen for the others
(`scripts/matugen-rank.sh`). A wallpaper with no such colour at all leaves the
theme's own accent in place.

Values in the `hyprland` section can follow the accent with `"token:<name>"`
references — the name of a `map` token, or one of `accent-1..5`:

```json
"accentFromWallpaper": true,
"hyprland": {
    "general:col.active_border": "token:accent-2",
    "plugin:hyprbars:col.text": "token:accent-2"
}
```

system24 uses this: the TUI look, with an accent that follows the wallpaper.
Such a theme needs a `matugen/` folder whose palette template writes
`M.source_color` (copy system24's) — so it is a folder theme: the flat file
`prism theme install <url>` downloads carries no matugen folder and keeps the
theme's own accent.

The GTK apps are styled by the theme too. The theme's matugen writes the whole
GTK palette, but libadwaita 1.6+ ignores those named colours — so after every
matugen run the engine republishes the palette as CSS variables (every
`@define-color window_bg_color …` becomes `--window-bg-color: …` in a `:root`
block, plus fallbacks for the newer variables and the accent entries patched
with the wallpaper ladder where one is active). GTK3's adw-gtk-theme reads the
named colours directly and needs no help. A theme whose `shape.rounding`
differs from the stock one rescales the GTK corner radii as well — system24's
GTK apps come out square, flat and grey like the shell.

The folder icons follow the accent: the engine re-points a user-local
Papirus-Dark overlay (`scripts/papirus-folders.sh`) at the folder colour
closest to the accent's hue — violet for system24, wallpaper-coloured when a
wallpaper accent is on, grey for a near-grey accent. The file manager picks
the change up the next time it opens. For the GTK3/GTK4 split to hold, the
icon theme also has to be set in gsettings (`org.gnome.desktop.interface
icon-theme`): GTK3 reads that source in preference to
`gtk-3.0/settings.ini` — install.sh seeds it.

The user keeps the last word: dashboard → Settings shows a **Matugen** switch
under the theme row while such a theme is on, and `prism matugen set false`
(also `set true`, `toggle`) does the same from a keybind or a script. Off, the
theme keeps its own accent. The choice is `user.matugen` in `config.json`.

### matugen — per theme

`themes/<name>/matugen/config.toml` is the theme's own matugen config: on
every wallpaper switch the shell runs `matugen -c <that config>`, so a theme
decides what its palette drives (prism generates `.state/colors.lua` for the
shell and the GTK colours). The shell runs it again when the theme is switched
on, so its files always match the active theme. A theme with
`accentFromWallpaper` always starts from matugen's most dominant colour (index
0), whatever `wallpaper.matugenIndex` says. A theme without a `matugen/` folder
gets none — wallpaper switches then recolour nothing, and GTK/kitty stay in the
last prism activation's colours.

> [!WARNING]
> A theme's hyprland part can say anything to the compositor (up to running
> commands through `hyprlandEval`) — only install themes you trust.

### metrics — optional layout overrides

A theme **may** bring its own spacing and panel sizes (px numbers; omitted keys
keep the prism values) — but the shipped themes deliberately don't: the core
owns the layout, so every theme renders the exact same geometry and only the
colours/fonts/shape differ:

| key | meaning | prism |
|---|---|---|
| `pageGap` | gaps between dashboard cards/sections | 14 |
| `columns` | Home tab column widths `[left, mid, right]` | `[372, 400, 330]` |
| `pageWidth` | dashboard card width | 1260 |
| `drawerWidth` | left drawer panel width | 420 |
| `clockWidth` / `clockHeight` | clock panel size | 780 / 648 |
| `pillWidth` / `pillHeight` | the mini clock pill | 270 / 60 |
| `notifWidth` | notification card width | 400 |
| `islandPad` | bar island side padding | 36 |

`midnight.json` and `catppuccin-mocha.json` are examples of themes with their
own character (glass vs flat pastel), not just palettes.

Fonts live in `themes/fonts/` and are listed in `fonts` so Quickshell loads
them before any text renders.

## Install one by URL

A theme JSON on the web installs straight into the picker:

```bash
qs ipc call theme install https://raw.githubusercontent.com/ForeverAlkash/system24/main/system24.json
```

It downloads into `themes/`, is checked to be a theme, fetches the fonts the
theme ships (its `fonts` list, from the same place) and shows up in
dashboard → Settings → Theme (a notification confirms). Re-running with the
same URL updates the file.

## Share yours

A theme is one JSON (plus font files if you ship any) — PR it into this
folder, or publish it anywhere and add a row to the
[wiki's theme list](https://github.com/ForeverAlkash/rice/wiki/Theme-list).
