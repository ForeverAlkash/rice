pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.common

// Theme files. `Config.user.theme` is "prism" — the wallpaper palette that
// matugen writes — or the name of a file in themes/. A theme file brings its
// own colours and nothing in it depends on the wallpaper. Theme.qml asks here
// first and falls back to the matugen palette, so "prism" is simply "no file".
Singleton {
    id: root

    readonly property string dir: Config.shellDir + "/themes"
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
    // frost the wallpaper behind overlay panels (shape.blur): Hyprland blurs
    // the layer surface itself when the theme asks for it
    readonly property bool blur: active && t.blur === true
    property var _blurApplied: null
    function syncBlurRule() {
        if (_blurApplied === blur)
            return;
        _blurApplied = blur;
        Quickshell.execDetached(["hyprctl", "keyword", "layerrule",
            blur ? "blur, prism-dashboard" : "noblur, prism-dashboard"]);
    }
    onBlurChanged: syncBlurRule()

    property var files: []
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

    // ---- loading ------------------------------------------------------------

    function apply(text) {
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
        const shape = j.shape ?? {};
        root.t = {
            tokens: tokens,
            spectrum: spectrum,
            rounding: shape.rounding !== undefined ? Number(shape.rounding) : 1,
            border: Math.max(0, Math.round(shape.border !== undefined ? Number(shape.border) : 1)),
            flat: shape.flat === true,
            labels: shape.labels === true,
            alpha: shape.alpha !== undefined ? Number(shape.alpha) : 1,
            glow: shape.glow !== undefined ? Number(shape.glow) : 1,
            blur: shape.blur === true,
            font: j.font ?? {},
            fonts: j.fonts ?? [],
            metrics: j.metrics ?? {}
        };
        syncBlurRule();
    }

    FileView {
        id: file
        path: Config.loaded && root.wanted ? root.dir + "/" + root.selected + ".json" : ""
        watchChanges: true
        printErrors: false
        // back to the wallpaper palette: drop the file's tokens at once — an
        // emptied path makes FileView neither reload nor fail, so t would stick
        onPathChanged: if (path === "") root.t = null;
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
        command: ["sh", "-c", "find \"$1\" -maxdepth 1 -type f -name '*.json' -exec basename {} .json \\; 2>/dev/null | sort", "ls", root.dir]
        stdout: StdioCollector {
            onStreamFinished: root.files = text.split("\n").filter(s => s !== "")
        }
    }

    // paint a file theme before any async IO lands: config.json + the theme
    // file are read synchronously here (blocking FileViews), so the very first
    // frame is themed — no prism flash on boot. The watched FileView load
    // confirms it right after.
    function bootSync() {
        if (root.t)
            return;
        try {
            const cfg = JSON.parse(bootConfig.text() || "{}");
            const sel = String(cfg.user?.theme ?? "prism");
            if (sel === "prism" || sel === "Dynamic" || !/^[\w.-]+$/.test(sel))
                return;
            bootTheme.path = dir + "/" + sel + ".json";
            const txt = bootTheme.text();
            if (txt)
                apply(txt);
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

    Component.onCompleted: {
        bootSync();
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
    // fonts the theme ships with, paths relative to themes/
    Repeater {
        model: root.active ? root.t.fonts : []
        FontLoader {
            required property string modelData
            source: Qt.resolvedUrl(root.dir + "/" + modelData)
        }
    }
}
