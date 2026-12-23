pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.common
import qs.services

// Theme files. `Config.user.theme` is "prism" — the wallpaper palette that
// matugen writes — or the name of a theme in themes/. A theme brings its own
// colours; with "accentFromWallpaper" its accent ladder takes the hue of the
// wallpaper's dominant colour instead (matugen's, see apply()). Theme.qml asks
// here first and falls back to the matugen palette, so "prism" is "no file".
Singleton {
    id: root

    readonly property string dir: Config.shellDir + "/themes"
    // folder themes live in themes/<name>/, flat ones in themes/<name>.json
    readonly property bool isFolder: (layouts[selected] ?? "").startsWith("dir:")
    // the theme file inside a folder theme: theme.json or <name>.json
    readonly property string themeFile: isFolder ? (layouts[selected] ?? "").split(":")[1] : selected + ".json"
    readonly property string themeDir: isFolder ? dir + "/" + selected : dir
    // the matugen config of the active theme: prism always ships one, file
    // themes only when they carry a matugen/ folder
    readonly property string matugenConfig: dir + "/" + (active ? selected : "prism") + "/matugen/config.toml"
    readonly property string selected: Config.loaded ? String(Config.user.theme) : "prism"
    // the wallpaper palette itself: no file. "Dynamic" is the old spelling, still honoured
    readonly property bool dynamicMode: selected === "prism" || selected === "Dynamic" || selected === ""
    // only a plain file name may become a path
    readonly property bool wanted: /^[\w.-]+$/.test(selected) && !root.dynamicMode
    // the parsed theme file; null while Dynamic, or when the file is missing or broken
    property var t: null
    readonly property bool active: t !== null
    readonly property var tokens: active ? t.tokens : ({})
    // layout metrics a theme may set its own: gaps, column widths, panel sizes
    readonly property var metrics: active ? t.metrics : ({})
    // fixed order behind Theme.accent(n)
    readonly property var spectrum: active ? t.spectrum : null
    readonly property real rounding: active ? t.rounding : 1
    readonly property int borderWidth: active ? t.border : 1
    readonly property bool flat: active && t.flat
    readonly property bool labels: active && t.labels
    readonly property bool squared: active && t.rounding === 0
    // surface glassiness and glow intensity multipliers (shape.alpha / shape.glow)
    readonly property real surfAlpha: active ? t.alpha : 1
    readonly property real glowScale: active ? t.glow : 1
    // shape.blur: Hyprland blurs the shell's dashboard layer while the theme is on
    readonly property bool blur: active && t.blur === true

    // ---- Hyprland decorations. Every theme owns a piece of Hyprland:
    // a top-level "hyprland" object with any config keys (Hyprland 0.55+
    // paths), applied through `hyprctl eval "hl.config({...})"`
    // (`hyprctl keyword` answers "unknown request" on these builds), plus
    // "hyprlandEval": raw Lua for anything the keys can't say (layerrules,
    // window rules). prism has a built-in profile too: its borders follow the
    // matugen palette and refresh on wallpaper switches, while a file theme
    // pins its own values and wallpapers stop touching them. A theme's
    // hyprland part can say anything — only install themes you trust.
    property string _hyprLast: ""
    property bool _hyprPending: false
    property int _hyprTries: 0
    property var hyprWant: ({})
    // the theme whose decorations Hyprland currently wears
    property string _appliedFor: "prism"
    // the last applied theme carried raw Lua? then leaving it needs a reload
    property bool _hyprNeedsReload: false
    // the active theme carries matugen and takes its accent from the wallpaper:
    // its own matugen config writes the dominant colour to .state on every
    // wallpaper switch. Only a folder theme can: a flat file has no matugen
    // folder, and then the palette on disk is whatever theme wrote it last
    readonly property bool themeMatugen: active && isFolder && t.accentFromWallpaper === true
    // ... and only while the user keeps it on (Settings → Matugen, `prism matugen`).
    // Before the config is read it counts as on; a stored "off" re-applies the theme
    readonly property bool matugenOn: !Config.loaded || Config.user.matugen !== false
    readonly property bool accentFromWallpaper: themeMatugen && matugenOn
    onMatugenOnChanged: if (themeMatugen)
        file.reload()

    // prism's own decorations — the palette owns the colours, the rest
    // mirrors hyprland.lua
    function prismProfile() {
        return {
            "decoration:rounding": "10",
            "general:border_size": "2",
            "general:col.active_border": hyprHex(Theme.primary) + " " + hyprHex(Theme.tertiary) + " 45deg",
            "general:col.inactive_border": hyprHex(Theme.surface) + " " + hyprHex(Theme.outline) + " 45deg",
            "decoration:shadow:enabled": "true",
            "decoration:shadow:color": "rgba(000000ff)",
            "plugin:hyprbars:enabled": "false"
        };
    }

    // is the hyprbars plugin loaded? (it comes up with Hyprland, a moment after us)
    property bool hyprbars: false
    property int _hyprbarsTries: 0
    function hyprbarsCheck() {
        hyprbarsProc.running = true;
    }
    Process {
        id: hyprbarsProc
        command: ["hyprctl", "plugin", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.includes("Plugin hyprbars")) {
                    root.hyprbars = true;
                    // the plugin comes up enabled by default: make the state match the theme
                    root.hyprSync();
                    return;
                }
                if (root._hyprbarsTries++ < 8)
                    hyprbarsWait.restart();
            }
        }
    }
    Timer {
        id: hyprbarsWait
        interval: 1000
        onTriggered: root.hyprbarsCheck()
    }

    // force: re-check even when the wanted state hasn't changed — for callers
    // that know something outside rewrote the live values (game mode's restore),
    // where the wanted-vs-live comparison below is the only reliable gate
    function hyprSync(force) {
        let want = {};
        let evals = [];
        let reloadFirst = false;
        if (root.t) {
            if (t.hyprland)
                for (const k in t.hyprland) {
                    let v = String(t.hyprland[k]);
                    // "token:<name>" pulls the colour from the theme's tokens, so
                    // keys like the window border follow a wallpaper-driven accent
                    const tm = v.match(/^token:([\w-]+)$/);
                    if (tm) {
                        const c = t.tokens[tm[1]];
                        if (c === undefined)
                            continue;                  // nothing behind it: Hyprland keeps its value
                        v = hyprHex(c);
                    }
                    want[k] = v;
                }
            if (t.hyprlandEval)
                for (const e of t.hyprlandEval)
                    if (typeof e === "string" && e !== "")
                        evals.push(e);
            // the hyprbars plugin's keys only apply while it is loaded; its
            // switch follows the theme: on when it styles the bars
            const hasBars = Object.keys(want).some(k => k.startsWith("plugin:hyprbars:"));
            if (hasBars && !hyprbars)
                for (const k in want)
                    if (k.startsWith("plugin:hyprbars:"))
                        delete want[k];
            if (hyprbars && want["plugin:hyprbars:enabled"] === undefined)
                want["plugin:hyprbars:enabled"] = String(hasBars);
            if (hyprbars && !hasBars)
                want["plugin:hyprbars:enabled"] = "false";
            // a NEW file theme starts from the config's own values; a
            // re-read of the same theme (accent refresh) must not reload —
            // the deferred reload parse races and erases the accent
            reloadFirst = _appliedFor !== selected;
            _hyprNeedsReload = evals.length > 0;
        } else {
            want = prismProfile();
            if (!hyprbars)
                delete want["plugin:hyprbars:enabled"];
            // the previous theme's raw Lua needs a reload to undo; a plain
            // palette update (same profile, new colours) doesn't
            reloadFirst = _appliedFor !== "prism" || _hyprNeedsReload;
        }
        if (Object.keys(want).length === 0)
            return;
        const last = JSON.stringify([want, blur, reloadFirst, evals]);
        if (!force && last === _hyprLast && !_hyprPending)
            return;
        _hyprLast = last;
        hyprWant = { want: want, blur: blur, evals: evals, reloadFirst: reloadFirst };
        // a snapshot is in flight: it will pick this request up when it lands
        if (hyprSnap.running) {
            _hyprPending = true;
            return;
        }
        hyprSnap.command = ["sh", "-c", 'for k in "$@"; do printf "%s " "$k"; hyprctl getoption -j "$k" 2>/dev/null | tr -d "\\n"; echo; done', "sh"].concat(Object.keys(want));
        hyprSnap.running = true;
    }

    // a colour the way Hyprland's config spells it: "rrggbbaa". (A colour's
    // toString() is no use here: it drops the alpha of an opaque colour.)
    function hyprHex(c) {
        const h = n => Math.round(n * 255).toString(16).padStart(2, "0");
        return h(c.r) + h(c.g) + h(c.b) + h(c.a);
    }

    // one value normalised for comparison: colour tokens become aarrggbb. The
    // theme's values are "rrggbbaa" (bare, rgba(..) or #..); `hyprctl getoption`
    // prints "aarrggbb"
    function hyprNorm(v, live) {
        const toks = String(v).trim().split(/\s+/).filter(t => t !== "");
        const norm = t => {
            const m = t.match(/^(?:rgba\(|#)?([0-9a-fA-F]{6,8})\)?$/);
            if (!m)
                return t.toLowerCase();
            const h = m[1].toLowerCase();
            if (h.length === 6)
                return "ff" + h;
            return live ? h : h.slice(6) + h.slice(0, 6);
        };
        return JSON.stringify(toks.map(norm));
    }

    // is the live value the wanted one? (plugin colour options answer with an int)
    function hyprSame(live, want) {
        let l = String(live ?? "");
        if (/^\d+$/.test(l) && /^(?:rgba\(|#)?[0-9a-fA-F]{6,8}\)?$/.test(String(want).trim().split(/\s+/)[0]))
            l = Number(l).toString(16).padStart(8, "0");
        return hyprNorm(l, true) === hyprNorm(want);
    }

    // the image the palette is made from: the one the last matugen run used
    // (the wallpaper, or the live wallpaper's frame)
    readonly property string matugenImage: Theme.wallpaper !== "" ? Theme.wallpaper : Config.wallpaper.copyTo
    // the seed index matugen starts from: a theme with a wallpaper accent
    // always wants the most dominant colour, whatever the palette theme is set to
    function matugenIndex() {
        return accentFromWallpaper ? 0 : Config.wallpaper.matugenIndex;
    }

    // the applied theme's matugen regenerates its palette files (prism: the
    // wallpaper palette; a theme with a matugen folder: its own colours plus
    // the wallpaper's dominant one). A theme without a matugen folder is skipped.
    function matugenRun(index) {
        matugenProc.command = ["sh", "-c",
            '[ -f "$2" ] || exit 0; matugen image "$1" -c "$2" -m "$3" $4 --source-color-index "$5" >/dev/null 2>&1',
            "sh", matugenImage, root.matugenConfig,
            Config.wallpaper.mode, Wallpapers.schemeArg, String(index)];
        matugenProc.running = true;
    }
    Process {
        id: matugenProc
        onExited: if (root.themeMatugen || !root.t) {
            gtkAccent();      // matugen's template just overwrote the variables block
            iconsAccent();
            appsSync();
        }
    }

    // ---- GTK theming ---------------------------------------------------------
    // A theme's matugen writes the whole GTK palette, but libadwaita 1.6+
    // ignores the named colours — so the engine republishes them as CSS
    // variables: every `@define-color window_bg_color …` becomes
    // `--window-bg-color: …` in a `:root` block, and a theme whose accent
    // follows the wallpaper gets its accent entries patched with the same
    // ladder the shell shows first (prism needs no patch — its palette already
    // carries the live wallpaper colours). A few 1.6+ variables the older
    // templates don't carry get fallbacks, and themes whose rounding differs
    // from the stock one rescale the GTK corner radii. GTK3's adw-gtk-theme
    // reads the named colours and needs none of this.
    //
    // Every matugen run (theme switches, wallpaper switches, dark/light) rewrites
    // the file from its template and wipes the block, so this repatches on every
    // palette update — the values are cheap to rewrite wholesale.
    function gtkAccent() {
        if (root.t && !themeMatugen)
            return;                       // a file theme without matugen owns nothing here
        const g3 = Config.home + "/.config/gtk-3.0/colors.css";
        const g4 = Config.home + "/.config/gtk-4.0/colors.css";
        if (gtk3View.path === g3)
            gtk3View.reload();
        else
            gtk3View.path = g3;
        if (gtk4View.path === g4)
            gtk4View.reload();
        else
            gtk4View.path = g4;
    }

    // every @define-color of the palette as a CSS variable; @references resolve
    function gtkVars(txt) {        const map = {};
        const re = /^@define-color ([\w-]+)\s+([^;]+);/gm;
        let m;
        while ((m = re.exec(String(txt))) !== null)
            map[m[1]] = m[2].trim();
        const resolve = v => {
            for (let d = 0; d < 8 && v.startsWith("@"); d++) {
                const next = map[v.slice(1)];
                if (next === undefined)
                    return undefined;
                v = next;
            }
            return v.startsWith("@") ? undefined : v;
        };
        const lines = [];
        for (const name in map) {
            const v = resolve(map[name]);
            if (v !== undefined)
                lines.push("  --" + name.replace(/_/g, "-") + ": " + v + ";");
        }
        // newer variables the prism-era template predates
        const fallbacks = [["headerbar_dim_shade_color", "shade_color"],
                           ["sidebar_shade_color", "shade_color"],
                           ["sidebar_border_color", "shade_color"],
                           ["thumbnail_bg_color", "card_bg_color"]];
        for (const fb of fallbacks)
            if (map[fb[0]] === undefined && map[fb[1]] !== undefined)
                lines.push("  --" + fb[0].replace(/_/g, "-") + ": " + resolve(map[fb[1]]) + ";");
        return lines.join("\n");
    }

    // corner radii follow the theme (system24: square windows and controls)
    function gtkShapeCss() {
        const r = Themes.rounding;
        if (r === 1 || !Themes.active)
            return "";
        const big = Math.round(12 * r);
        const small = Math.round(6 * r);
        return "/* >>> gtk shape >>> */\n"
            + "window.csd, .card, popover, menu { border-radius: " + big + "px; }\n"
            + "button, entry { border-radius: " + small + "px; }\n"
            + "/* <<< gtk shape <<< */";
    }

    function gtkAccentText(txt, isGtk4) {
        let s = String(txt);
        if (themeMatugen && root.t) {
            const p = hyprHex(t.tokens.primary).slice(0, 6);
            const pc = hyprHex(t.tokens.primaryContainer).slice(0, 6);
            s = s
                .replace(/^@define-color accent_color .*$/m, "@define-color accent_color #" + p + ";")
                .replace(/^@define-color accent_bg_color .*$/m, "@define-color accent_bg_color #" + pc + ";");
        } else if (!root.t && Theme.palTo["primary"] !== undefined) {
            // prism: the accents come straight from the palette (final values,
            // not the cross-fade the live properties may be in the middle of)
            s = s
                .replace(/^@define-color accent_color .*$/m,
                    "@define-color accent_color " + hyprHex(Theme.palTo["primary"]).slice(0, 6) + ";")
                .replace(/^@define-color accent_bg_color .*$/m,
                    "@define-color accent_bg_color " + hyprHex(Theme.palTo["primary_container"]).slice(0, 6) + ";");
        }
        if (!isGtk4)
            return s;
        s = s.replace(/\/\* >>> gtk shape >>> \*\/[\s\S]*?\/\* <<< gtk shape <<< \*\//g, "");
        const block = ":root {\n" + gtkVars(s) + "\n}";
        if (s.includes("--accent-bg-color:"))
            s = s.replace(/:root \{[^}]*--accent-bg-color:[^}]*\}/, block);
        else
            s = s.replace(/\s*$/, "\n\n" + block + "\n");
        const shape = gtkShapeCss();
        if (shape !== "")
            s = s.replace(/\s*$/, "\n" + shape + "\n");
        return s;
    }

    FileView {
        id: gtk3View
        watchChanges: false
        printErrors: false
        onLoaded: if (!root.t || root.themeMatugen)
            setText(root.gtkAccentText(text(), false))
    }
    FileView {
        id: gtk4View
        watchChanges: false
        printErrors: false
        onLoaded: if (!root.t || root.themeMatugen)
            setText(root.gtkAccentText(text(), true))
    }

    // ---- Spotify and Discord accents -----------------------------------------
    // The media apps take the theme's accent too. Spotify: a "rice" spicetify
    // theme generated from the tokens (neutrals included, so it follows any
    // theme) — `spicetify apply` restarts Spotify, so it only runs when the
    // generated scheme really changed. Discord: the accent lines of the
    // installed BetterDiscord theme are patched in place; BetterDiscord
    // hot-reloads its themes folder. Prism falls back to its own palette.
    property string _appsSig: ""
    property color _appsA2: "transparent"
    property color _appsA5: "transparent"
    function appsAccent(n) {
        if (themeMatugen && root.t)
            return t.tokens["accent-" + n] ?? (n <= 3 ? t.tokens.primary : t.tokens.primaryContainer);
        if (!root.t && Theme.palTo["primary"] !== undefined)
            return n <= 3 ? Theme.palTo["primary"] : Theme.palTo["primary_container"];
        if (root.t)
            return t.tokens["accent-" + n] ?? (n <= 3 ? t.tokens.primary : t.tokens.primaryContainer);
        return undefined;
    }
    function appsSync() {
        const a2 = appsAccent(2);
        const a5 = appsAccent(5);
        if (a2 === undefined || a5 === undefined)
            return;
        _appsA2 = a2;
        _appsA5 = a5;
        const sig = (root.t ? root.t.name : "prism") + hyprHex(a2) + hyprHex(a5);
        if (sig === _appsSig)
            return;
        _appsSig = sig;
        const bd = Config.home + "/.config/BetterDiscord/themes/system24.theme.css";
        if (bdView.path === bd)
            bdView.reload();
        else
            bdView.path = bd;
        const sp = Config.home + "/.config/spicetify/Themes/system24/color.ini";
        if (spSrcView.path === sp)
            spSrcView.reload();
        else
            spSrcView.path = sp;
    }

    // a hex the way spicetify's color.ini spells it: no "#"
    function iniHex(col) {
        return hyprHex(col).slice(0, 6);
    }
    // one color.ini row of the spicetify theme: [key, ladder accent index] —
    // only the accent fields get swapped for the theme's ladder, everything
    // else stays the author's
    property var _spRows: [
        ["button", 4],
        ["button-active", 2],
        ["notification", 4],
        ["border-hover", 2]
    ]
    function spPatchedIni(source) {
        let out = [];
        let section = "";
        for (const line of String(source).split("\n")) {
            const sec = line.match(/^\[(.+)]/);
            if (sec) {
                section = sec[1].toLowerCase();
                out.push(line);
                continue;
            }
            const kv = line.match(/^([\w-]+)\s*=\s*(.+)$/);
            if (section === "system24" && kv) {
                let hit = null;
                for (const r of _spRows)
                    if (r[0] === kv[1])
                        hit = r;
                if (hit) {
                    const c = appsAccent(hit[1]);
                    console.log("[sp] " + kv[1] + " -> " + (c !== undefined ? hyprHex(c).slice(0, 6) : "UNDEFINED"));
                    out.push(kv[1] + " = " + (c !== undefined ? iniHex(c) : kv[2]));
                    continue;
                }
            }
            out.push(line);
        }
        return out.join("\n");
    }

    function bdText(txt) {
        return String(txt).replace(/^    --accent-[1-5]: .*$/gm, line => {
            const n = Number(line.match(/--accent-([1-5])/)[1]);
            return "    --accent-" + n + ": #" + hyprHex(appsAccent(n)).slice(0, 6) + "; /* rice accent */";
        });
    }

    FileView {
        id: bdView
        watchChanges: false
        printErrors: false
        onLoaded: {
            const patched = root.bdText(text());
            if (patched !== text())
                // atomic replace through ~/.cache: swapping the inode directly
                // made BetterDiscord drop the theme, a non-atomic write could be
                // read half-written and fail to compile — same end result
                Utils.sh("mkdir -p ~/.cache/rice; printf '%s' \"$1\" > ~/.cache/rice/bd.css.tmp && mv ~/.cache/rice/bd.css.tmp \"$2\"", patched, bdView.path);
        }
    }
    // the installed spicetify theme's own color.ini (OkilSaber's system24):
    // only the accent fields get swapped for the theme's ladder — everything
    // else stays the author's — and `spicetify apply` restarts Spotify only
    // when the patch actually changed
    property string _spIniLast: ""
    function spWrite(source) {
        const content = spPatchedIni(source);
        if (content === _spIniLast || content === source)
            return;
        _spIniLast = content;
        // write lands immediately; the apply — which restarts Spotify — is
        // debounced so rapid wallpaper switching runs it once, with the final
        // scheme, and only when Spotify is already open (it never gets launched)
        Utils.sh("printf '%s' \"$1\" > \"$2\"", content, Config.home + "/.config/spicetify/Themes/system24/color.ini");
        spApplyTimer.restart();
    }
    Timer {
        id: spApplyTimer
        interval: 5000
        onTriggered: Utils.sh("pgrep -x spotify >/dev/null 2>&1 && { sleep 1; spicetify apply >/dev/null 2>&1; }")
    }
    FileView {
        id: spSrcView
        watchChanges: false
        printErrors: false
        onLoaded: root.spWrite(text())
    }

    // ---- icon accent ----------------------------------------------------------
    // The file manager's folders follow the accent too: the user-local Papirus
    // overlay (scripts/papirus-folders.sh) is re-pointed at the folder colour
    // closest to the accent's hue — grey when the accent has almost none. The
    // script no-ops when the colour already matches.
    property string _iconsLast: ""
    function iconsAccent() {
        const c = themeMatugen && root.t ? t.tokens.primary
                : !root.t ? Theme.palTo["primary"]
                : t.tokens.primary;
        if (c === undefined)
            return;
        const lch = oklchOf(c.r, c.g, c.b);
        let name = "grey";
        if (lch[1] >= 0.045) {
            const h = lch[2];
            name = h < 20 || h >= 340 ? "red"
                 : h < 45 ? "orange"
                 : h < 70 ? "yellow"
                 : h < 95 ? "brown"
                 : h < 145 ? "green"
                 : h < 180 ? "teal"
                 : h < 210 ? "cyan"
                 : h < 245 ? "blue"
                 : h < 270 ? "bluegrey"
                 : h < 315 ? "violet"
                 : "magenta";
        }
        if (name === _iconsLast)
            return;
        _iconsLast = name;
        console.log("[icons] folder colour -> " + name);
        Utils.sh(Config.shellDir + "/scripts/papirus-folders.sh \"$1\"", name);
    }

    // ---- wallpaper accent ---------------------------------------------------
    // matugen ranks a wallpaper's colours, most dominant first — and the first
    // one is often a near-black or a grey. The accent takes the first that is
    // clearly neither; when the one in the palette doesn't qualify, the other
    // ranked colours are asked for, once per wallpaper.
    property string _probeKey: ""         // the palette (wallpaper + colour) a probe is about
    property string _probeState: "idle"   // idle | running | none (nothing usable in it)
    property string _probeFor: ""
    property bool _probeAgain: false
    function accentProbe(key) {
        if (probeProc.running) {
            _probeAgain = true;
            return;
        }
        _probeFor = key;
        probeProc.command = ["sh", Config.shellDir + "/scripts/matugen-rank.sh", matugenImage, "1"];
        probeProc.running = true;
        probeWatch.restart();
    }
    // a probe that never answers (matugen gone, a run that wrote nothing) must
    // not keep the theme waiting: the theme's own accent it is
    Timer {
        id: probeWatch
        interval: 6000
        onTriggered: if (root._probeState === "running") {
            root._probeState = "none";
            file.reload();
        }
    }
    Process {
        id: probeProc
        stdout: StdioCollector {
            onStreamFinished: {
                // a newer palette came in meanwhile: its own probe is on its way
                if (_probeFor !== _probeKey)
                    return;
                if (!root.accentFromWallpaper) {
                    _probeState = "idle";            // dropped: ask again should this palette matter later
                    return;
                }
                for (const line of text.split("\n")) {
                    const i = line.indexOf("\t");
                    if (i <= 0)
                        continue;
                    try {
                        // matugen 4 nests the value ("default": { color }), older ones don't
                        const sc = JSON.parse(line.slice(i + 1)).colors.source_color.default;
                        if (usable(oklchOfHex(typeof sc === "string" ? sc : sc.color))) {
                            matugenRun(Number(line.slice(0, i)));   // the palette carries it: apply() follows
                            return;
                        }
                    } catch (e) {}
                }
                // a grey wallpaper: the theme's own accent it is
                _probeState = "none";
                file.reload();
            }
        }
        onExited: if (_probeAgain) {
            _probeAgain = false;
            accentProbe(_probeKey);
        }
    }

    function hyprApplyNow(req) {
        const was = _appliedFor;
        _appliedFor = root.t ? selected : "prism";
        if (was !== _appliedFor)
            matugenRun(matugenIndex());
        const steps = [];
        if (req.reloadFirst) {
            steps.push("hyprctl reload");
            // the reload's re-parse is deferred: give it time to land before
            // the theme values, or it overwrites them
            steps.push("sleep 0.35");
        }
        steps.push('hyprctl eval "$1"');
        if (req.blur)
            steps.push('hyprctl eval "$2"');
        const args = ["hl.config(" + hyprLua(req.want) + ")", 'hl.config({ layerrule = { "blur, prism-dashboard" } })'];
        for (const e of req.evals)
            args.push(e);
        Quickshell.execDetached(["sh", "-c", steps.join("; "), "sh"].concat(args));
    }

    // a flat "a:b:c" -> value map becomes nested Lua: { a = { ["b.c"] = value } }
    function hyprLua(map) {
        const tree = {};
        for (const k in map) {
            const parts = k.split(":");
            let node = tree;
            for (let i = 0; i < parts.length - 1; i++) {
                if (typeof node[parts[i]] !== "object" || node[parts[i]] === null)
                    node[parts[i]] = {};
                node = node[parts[i]];
            }
            node[parts[parts.length - 1]] = map[k];
        }
        return luaTable(tree);
    }

    function luaTable(node) {
        const out = [];
        for (const k in node)
            out.push('["' + k + '"] = ' + (typeof node[k] === "object" && node[k] !== null ? luaTable(node[k]) : luaValue(String(node[k]))));
        return "{ " + out.join(", ") + " }";
    }

    function luaValue(v) {
        if (v === "true" || v === "false")
            return v;
        if (/^-?\d+(\.\d+)?$/.test(v))
            return v;
        // colours: "#rrggbb[aa]", "rrggbbaa", "rgba(rrggbbaa)" — one is a plain
        // string, several make a gradient table { colors = {...}, angle = N }
        const toks = v.trim().split(/\s+/);
        const isCol = t => /^(?:rgba\(|#)?(?:[0-9a-fA-F]{8}|[0-9a-fA-F]{6})\)?$/.test(t) || t.startsWith("rgba(");
        if (toks.every(t => isCol(t) || /^\d+deg$/.test(t))) {
            const cols = toks.filter(isCol).map(t => {
                const m = t.match(/([0-9a-fA-F]{6,8})/);
                return '"rgba(' + (m[1].length === 6 ? m[1] + "ff" : m[1]) + ')"';
            });
            const angle = toks.find(t => /^\d+deg$/.test(t));
            if (cols.length === 1 && !angle)
                return cols[0];
            return "{ colors = { " + cols.join(", ") + " }" + (angle ? ", angle = " + angle.replace("deg", "") : "") + " }";
        }
        return '"' + v.replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';
    }

    // live values of the requested keys, to tell "already applied" from a
    // real change (a scene reload must not reload Hyprland; a restarted
    // Hyprland with the theme still on must)
    Process {
        id: hyprSnap
        stdout: StdioCollector {
            onStreamFinished: {
                const live = {};
                for (const line of text.split("\n")) {
                    const i = line.indexOf(" ");
                    if (i <= 0)
                        continue;
                    try {
                        const o = JSON.parse(line.slice(i + 1));
                        // getoption packs the value under a type key
                        const v = o.gradient ?? o.str ?? o.int ?? o.float ?? o.bool;
                        if (v !== undefined && v !== null)
                            live[line.slice(0, i)] = String(v);
                    } catch (e) {}
                }
                // Hyprland's socket isn't up yet: try again shortly
                if (Object.keys(live).length === 0) {
                    if (_hyprTries++ < 10)
                        hyprRetry.restart();
                    return;
                }
                _hyprTries = 0;
                let stale = false;
                for (const k in hyprWant.want)
                    if (!hyprSame(live[k] ?? "", hyprWant.want[k]))
                        stale = true;
                if (stale || _hyprPending)
                    hyprApplyNow(hyprWant);
                _hyprPending = false;
            }
        }
    }

    Timer {
        id: hyprRetry
        interval: 1000
        onTriggered: hyprSnap.running = true
    }

    // prism's borders follow the wallpaper: the palette cross-fades for a
    // moment first, so apply what it settled on. A wallpaper-accent theme
    // rebuilds its ladder as soon as the new palette lands.
    Connections {
        target: Theme
        function onPalToChanged() {
            if (!root.t)
                prismPal.restart();                     // prism: palette borders
        }
        function onPalVersionChanged() {
            if (root.accentFromWallpaper)
                file.reload();                          // new dominant colour → apply → gtkAccent
            else {
                gtkAccent();                            // the wallpaper matugen rewrote the GTK files
                iconsAccent();
                // no appsSync here: a wallpaper switch must not touch Spotify
                // or Discord (spicetify apply would launch Spotify, and rewriting
                // the BetterDiscord theme on every switch got it disabled)
            }
        }
    }

    // Hyprland re-reads its config on every hyprland.lua change (or a manual
    // `hyprctl reload`), and the re-read reverts the theme's decorations to the
    // static config values — re-apply after every reload
    Connections {
        target: Hypr
        function onConfigReloadsChanged() {
            hyprSync(true);
        }
    }
    Timer {
        id: prismPal
        interval: 1700
        onTriggered: if (!root.t) root.hyprSync()
    }

    property var files: []
    property var layouts: ({})
    readonly property var names: ["prism"].concat(files)

    // the theme's colour for a token, else whatever the caller uses without one
    function c(name, fallback) {
        return active && t.tokens[name] !== undefined ? t.tokens[name] : fallback;
    }
    // font family for a role: "text" | "display" | "mono"
    function s(role, fallback) {
        return active && t.font[role] ? t.font[role] : fallback;
    }
    // layout metric: gap/pad/panel sizes a theme brings its own of
    function m(name, fallback) {
        return active && t.metrics[name] !== undefined ? t.metrics[name] : fallback;
    }

    // theme files in themes/
    function load() {
        if (!listProc.running)
            listProc.running = true;
    }
    // read the selected file again (for a watch an editor's rename-save broke)
    function refresh() {
        if (wanted)
            file.reload();
    }
    // prism -> first file -> ... -> prism
    function cycle() {
        const l = names;
        Config.user.theme = l[(l.indexOf(selected) + 1) % l.length];
    }
    // the Settings switch and `prism matugen set|toggle`: a theme that carries
    // matugen on or off — its accent follows the wallpaper, or stays its own
    function setMatugen(on) {
        if (!themeMatugen || matugenOn === on)
            return;
        Config.user.matugen = on;
        Osd.show("toggle", "palette", on ? "Matugen on · the accent follows the wallpaper" : "Matugen off · the theme's own accent", -1);
    }

    // ---- loading ------------------------------------------------------------

    // `name` is the theme the text belongs to and `folder` whether it comes
    // from a theme folder: bootSync knows both before the config (and so
    // `selected`, `isFolder`) is in
    function apply(text, name, folder) {
        const self = name ?? selected;
        if (text === "") {
            root.t = null;
            return;
        }
        let j = null;
        try {
            j = JSON.parse(text);
        } catch (e) {}
        if (!j || typeof j !== "object" || !j.colors || !j.map) {
            console.warn("[themes] " + selected + ".json is not a theme (needs \"colors\" and \"map\") — back to the wallpaper palette");
            root.t = null;
            return;
        }
        // wallpaper accent: accent-1…5 keep the theme's own lightness steps and
        // take the hue of the wallpaper's dominant colour — the one matugen wrote
        // to the palette — and its vividness where it has more. A flat file
        // (installed by URL) has no matugen folder and keeps its own accent,
        // and so does the theme while its matugen is switched off
        if (j.accentFromWallpaper === true && (folder ?? isFolder) && matugenOn)
            accentLadder(j, self);
        const tokens = {};
        for (const name in j.map) {
            const col = named(j.map[name], j.colors);
            if (col !== undefined)
                tokens[name] = col;
        }
        const spectrum = [];
        for (const x of j.accents ?? []) {
            const col = named(x, j.colors);
            if (col !== undefined)
                spectrum.push(col);
        }
        if (spectrum.length === 0 && tokens.primary !== undefined)
            spectrum.push(tokens.primary);
        // keep the resolved accent ladder reachable for "token:<name>" values
        // in the hyprland section (the window border etc.)
        for (let i = 1; i <= 5; i++) {
            const c = colorOf(j.colors["accent-" + i] ?? "", j.colors, 0);
            if (c !== undefined)
                tokens["accent-" + i] = c;
        }
        const shape = j.shape ?? {};
        // Hyprland decorations: every key passes, stringified
        const hyprland = {};
        for (const k in (j.hyprland ?? {}))
            hyprland[k] = String(j.hyprland[k]);
        root.t = {
            name: self,
            tokens: tokens,
            spectrum: spectrum,
            rounding: shape.rounding !== undefined ? Number(shape.rounding) : 1,
            border: Math.max(0, Math.round(shape.border !== undefined ? Number(shape.border) : 1)),
            flat: shape.flat === true,
            labels: shape.labels === true,
            alpha: shape.alpha !== undefined ? Number(shape.alpha) : 1,
            glow: shape.glow !== undefined ? Number(shape.glow) : 1,
            blur: shape.blur === true,
            accentFromWallpaper: j.accentFromWallpaper === true,
            hyprland: hyprland,
            font: j.font ?? {},
            fonts: j.fonts ?? [],
            metrics: j.metrics ?? {}
        };
        hyprSync();
        gtkAccent();            // a theme with matugen: the GTK accent follows its own tokens
        iconsAccent();          // and the file manager's folders follow every theme's accent
        appsSync();             // Spotify and Discord follow the accent too
    }

    FileView {
        id: file
        // the theme list tells a folder theme from a flat one; until it is in
        // (bootSync has painted the theme already) nothing is read
        path: Config.loaded && root.wanted && layouts[selected] !== undefined ? (isFolder ? dir + "/" + selected + "/" + themeFile : dir + "/" + selected + ".json") : ""
        watchChanges: true
        printErrors: false
        // back to the wallpaper palette: drop the file's tokens at once — an
        // emptied path makes FileView neither reload nor fail, so t would stick
        onPathChanged: if (path === "") {
            root.t = null;
            hyprSync();                                 // prism's decorations again
        }
        onLoaded: root.apply(text())
        onLoadFailed: {
            if (path !== "")
                console.warn("[themes] can't read " + path + " — back to the wallpaper palette");
            root.t = null;
        }
        // editors save through a rename: pick the new file up once it settles
        onFileChanged: settle.restart()
    }

    Timer {
        id: settle
        interval: 250
        onTriggered: file.reload()
    }

    Process {
        id: listProc
        command: ["sh", "-c", "cd \"$1\" 2>/dev/null || exit 0; for d in */; do n=\"${d%/}\"; [ \"$n\" = prism ] && continue; if [ -f \"$d/theme.json\" ]; then echo \"dir:$n:theme.json\"; elif [ -f \"$d/$n.json\" ]; then echo \"dir:$n:$n.json\"; fi; done; for f in *.json; do [ -f \"$f\" ] && echo \"flat:${f%.json}\"; done", "ls", root.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = [];
                const l = {};
                for (const line of text.split("\n")) {
                    const i = line.indexOf(":");
                    if (i <= 0)
                        continue;
                    const kind = line.slice(0, i);
                    const rest = line.slice(i + 1);
                    const c2 = rest.indexOf(":");
                    const n = c2 > 0 ? rest.slice(0, c2) : rest;
                    if (n !== "") {
                        f.push(n);
                        l[n] = c2 > 0 ? kind + ":" + rest.slice(c2 + 1) : kind;
                    }
                }
                f.sort();
                root.files = f;
                root.layouts = l;
            }
        }
    }

    // paint a file theme before any async IO lands: config.json + the theme
    // file are read synchronously here (blocking FileViews), so the very first
    // frame is themed — no prism flash on boot. The watched FileView load
    // confirms it right after.
    function bootSync() {
        if (root.t)
            return;
        // at boot Config isn't loaded yet — read config.json synchronously;
        // on a scene reload use the live value instead (the disk write may lag)
        let sel;
        if (Config.loaded)
            sel = String(Config.user.theme);
        else {
            try {
                const cfg = JSON.parse(bootConfig.text() || "{}");
                sel = String(cfg.user?.theme ?? "prism");
            } catch (e) {
                return;
            }
        }
        if (sel === "prism" || sel === "Dynamic" || !/^[\w.-]+$/.test(sel))
            return;
        try {
            // a folder theme: theme.json or <name>.json inside; a flat one: <name>.json
            for (const f of [dir + "/" + sel + "/theme.json", dir + "/" + sel + "/" + sel + ".json", dir + "/" + sel + ".json"]) {
                bootTheme.path = f;
                if (bootTheme.text() !== "")
                    break;
            }
            const txt = bootTheme.text();
            if (txt)
                apply(txt, sel, bootTheme.path.includes("/" + sel + "/"));
        } catch (e) {}
    }

    // blocking, one-shot boot readers (never watched)
    FileView {
        id: bootConfig
        path: Config.shellDir + "/config.json"
        preload: true
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: bootTheme
        preload: true
        blockLoading: true
        printErrors: false
    }
    // the palette matugen left behind: a wallpaper-accent theme reads its
    // dominant colour from here before the palette reader lands
    FileView {
        id: bootPalette
        path: Config.paths.matugenColors
        preload: true
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        hyprbarsCheck();
        bootSync();
        hyprSync();
        root.load();
    }

    // ---- colours ------------------------------------------------------------
    // `map` and `accents` entries name a colour from `colors`, or are a colour
    // themselves ("#rrggbb"). `colors` values may be "#rrggbb[aa]", "oklch(L% C H
    // [/ A])", "hsl(H S% L%[, A])" or "var(--other)".

    // a value naming a colour in `colors`, else read as a colour itself
    function named(value, colors) {
        if (typeof value !== "string")
            return undefined;
        const key = value.trim();
        if (colors[key] !== undefined)
            return colorOf(colors[key], colors, 0);
        return colorOf(key, colors, 0);
    }

    function colorOf(str, colors, depth) {
        const s = String(str).trim();
        let m = s.match(/^var\(--([\w-]+)\)$/);
        if (m)
            return depth < 8 && colors[m[1]] !== undefined ? colorOf(colors[m[1]], colors, depth + 1) : undefined;
        m = s.match(/^oklch\(\s*([\d.]+)%\s+([\d.]+)\s+([\d.]+)\s*(?:\/\s*([\d.]+)\s*)?\)$/i);
        if (m)
            return oklch(Number(m[1]) / 100, Number(m[2]), Number(m[3]), m[4] === undefined ? 1 : Number(m[4]));
        m = s.match(/^hsla?\(\s*([\d.]+)\s*,\s*([\d.]+)%\s*,\s*([\d.]+)%\s*(?:,\s*([\d.]+)\s*)?\)$/i);
        if (m)
            return Qt.hsla(Number(m[1]) / 360, Number(m[2]) / 100, Number(m[3]) / 100, m[4] === undefined ? 1 : Number(m[4]));
        // hex -> a FRESH colour per call. Reading a shared property here (the old
        // `box.c` trick) handed every token the same, last-parsed colour.
        m = s.match(/^#([0-9a-f]{3}|[0-9a-f]{4}|[0-9a-f]{6}|[0-9a-f]{8})$/i);
        if (!m)
            return undefined;
        const h = m[1];
        const d = n => parseInt(n, 16) / 255;
        if (h.length <= 4)
            return Qt.rgba(d(h[0] + h[0]), d(h[1] + h[1]), d(h[2] + h[2]), h.length === 4 ? d(h[3] + h[3]) : 1);
        return Qt.rgba(d(h.slice(0, 2)), d(h.slice(2, 4)), d(h.slice(4, 6)), h.length === 8 ? d(h.slice(6, 8)) : 1);
    }

    // ---- wallpaper accent ---------------------------------------------------
    // sRGB (0..1) -> OKLCH: [L, C, H°]
    function oklchOf(r, g, b) {
        const f = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        r = f(r); g = f(g); b = f(b);
        const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
        const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
        const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
        const a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s;
        const b2 = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s;
        return [0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s, Math.hypot(a, b2),
                (Math.atan2(b2, a) * 180 / Math.PI + 360) % 360];
    }
    // "#rrggbb" -> OKLCH
    function oklchOfHex(hex) {
        const h = String(hex).replace("#", "");
        return oklchOf(parseInt(h.slice(0, 2), 16) / 255, parseInt(h.slice(2, 4), 16) / 255, parseInt(h.slice(4, 6), 16) / 255);
    }
    // clearly a colour: matugen's most dominant one is often a grey (no chroma)
    // or a near-black (no lightness), and neither says what the wallpaper is
    function usable(lch) {
        return lch !== undefined && lch[0] >= 0.3 && lch[1] >= 0.06;
    }

    // Re-hues the theme's accent ladder (accent-1…5) after the wallpaper's
    // dominant colour — the one the palette holds. matugen's most dominant
    // colour is often a near-black or a grey: when it doesn't qualify, the
    // other ranked colours are asked for (once per wallpaper), and until one
    // lands the theme keeps the accent it shows now.
    function accentLadder(j, name) {
        let s = Theme.palTo["source_color"];
        let image = Theme.wallpaper;
        if (s === undefined && !Config.loaded) {
            // boot: the palette reader hasn't landed yet — take the file as it was left
            const txt = bootPalette.text();
            const mc = txt.match(/M\.source_color\s*=\s*"rgba\(([0-9a-fA-F]{6})/);
            if (mc)
                s = Theme.rgb(mc[1]);
            const mi = txt.match(/M\.image\s*=\s*"([^"]*)"/);
            if (mi)
                image = mi[1];
        }
        if (s === undefined)
            return;                                  // no palette: the theme's own ladder
        const src = oklchOf(s.r, s.g, s.b);
        const hex = Qt.rgba(s.r, s.g, s.b, 1).toString();
        if (!usable(src)) {
            const key = image + ":" + hex;
            if (_probeKey !== key || _probeState === "idle") {
                _probeKey = key;
                _probeState = "running";
                accentProbe(key);
            }
            if (_probeState === "none")
                return;                              // a grey wallpaper: the theme's own ladder stands
            // still asking: keep the accent this theme shows now, if it is on
            const shown = root.t && root.t.name === selected ? root.t.tokens : null;
            if (!shown)
                return;
            for (let i = 1; i <= 5; i++)
                if (shown["accent-" + i] !== undefined && j.colors["accent-" + i] !== undefined)
                    j.colors["accent-" + i] = shown["accent-" + i];
            return;
        }
        console.log("[themes] " + name + ": accent from wallpaper " + hex);
        _probeState = "idle";                         // this palette needs no probe
        probeWatch.stop();
        // at least as vivid as the theme's own accent, never louder than this
        const vivid = Math.min(src[1], 0.22);
        for (let i = 1; i <= 5; i++) {
            const own = colorOf(j.colors["accent-" + i], j.colors, 0);
            if (own === undefined)
                continue;
            const o = oklchOf(own.r, own.g, own.b);
            j.colors["accent-" + i] = oklch(o[0], Math.max(o[1], vivid), src[2], own.a);
        }
    }

    // oklch -> sRGB. L 0..1, C, hue in degrees.
    function oklch(L, C, h, a) {
        const lin = c => {
            const rad = h * Math.PI / 180;
            const A = c * Math.cos(rad), B = c * Math.sin(rad);
            const l_ = L + 0.3963377774 * A + 0.2158037573 * B;
            const m_ = L - 0.1055613458 * A - 0.0638541728 * B;
            const s_ = L - 0.0894841775 * A - 1.2914855480 * B;
            const l = l_ * l_ * l_, m = m_ * m_ * m_, s = s_ * s_ * s_;
            return [+4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
                    -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
                    -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s];
        };
        let rgb = lin(C);
        // outside sRGB: pull the chroma back in (as browsers do) instead of clipping
        const out = v => v.map(x => x < 0 || x > 1).reduce((p, q) => p || q, false);
        if (out(rgb)) {
            let lo = 0, hi = C;
            for (let i = 0; i < 20; i++) {
                const mid = (lo + hi) / 2;
                if (out(lin(mid)))
                    hi = mid;
                else
                    lo = mid;
            }
            rgb = lin(lo);
        }
        const gam = v => v <= 0.0031308 ? 12.92 * v : 1.055 * Math.pow(v, 1 / 2.4) - 0.055;
        const f = v => Math.min(1, Math.max(0, gam(v)));
        return Qt.rgba(f(rgb[0]), f(rgb[1]), f(rgb[2]), a);
    }

    // ---- fonts --------------------------------------------------------------
    // fonts the theme ships with, paths relative to its own folder
    Repeater {
        model: root.active ? root.t.fonts : []
        FontLoader {
            required property string modelData
            source: Qt.resolvedUrl(root.themeDir + "/" + modelData)
        }
    }
}
