# Theme files

A theme is one JSON file in `themes/`: `themes/<name>.json`. Pick it with the
Theme row in dashboard → Settings (writes `user.theme` in `config.json`, or
`qs ipc call theme use <name>`).

`"prism"` (the default) is no file at all — the wallpaper palette that matugen
writes. A theme file instead brings fixed colours: nothing depends on the
wallpaper, switching wallpapers does not recolour the shell. A broken or
missing file falls back to the wallpaper palette with a warning in `qs log`.

## Format

```jsonc
{
    "colors": { ... },     // named colours, any format below
    "map":     { ... },    // shell token -> a name from colors (or a colour)
    "accents": [ ... ],    // spectrum behind Theme.accent(n), in order
    "font":    { "text": "...", "display": "...", "mono": "..." },
    "fonts":   [ "fonts/SomeFont-Regular.ttf", ... ],  // shipped files, relative to themes/
    "shape":   { "rounding": 8, "border": 1, "flat": false, "labels": false },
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

A theme may restyle Hyprland's windows too: rounding, borders, the shadow.
Keys are Hyprland 0.55+ option paths from a fixed whitelist (nothing else gets
through — a downloaded theme can't reach `exec` or binds):

```json
"hyprland": {
    "decoration:rounding": 14,
    "general:border_size": 1,
    "general:col.active_border": "rgba(46aec5ff) rgba(58bed5ff) 45deg",
    "general:col.inactive_border": "rgba(16181dff)",
    "decoration:shadow:enabled": false
}
```

Also allowed: `decoration:shadow:color`, `decoration:shadow:range`,
`decoration:shadow:render_power`, and the window title bars of the
[hyprbars](https://github.com/hyprwm/hyprland-plugins) plugin when it is
loaded — `plugin:hyprbars:enabled`, `bar_height`, `bar_color`,
`bar_text_font`, `bar_text_size`, `bar_text_weight`, `bar_text_align`,
`bar_padding`, `bar_precedence_over_border`, `col.text`. A theme that sets any
of them turns the bars on; the others turn them off. Without the plugin these
keys are simply skipped, so the theme keeps working. Colours are `#rrggbbaa`, `rrggbbaa` or
`rgba(rrggbbaa)`; several plus an angle make a gradient. Keys a theme leaves
out stay as the user's own Hyprland config has them, and switching back to
`prism` reloads that config — the user's decorations come back untouched.

`shape.blur: true` additionally lets Hyprland blur the shell's dashboard layer.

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
