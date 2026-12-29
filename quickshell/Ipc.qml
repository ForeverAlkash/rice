import QtQuick
import Quickshell
import Quickshell.Io
import qs.common
import qs.services

// `qs ipc call <target> <function> [args]` — the full list is on the repo wiki (IPC).
Scope {
    IpcHandler {
        target: "snow"
        function enable(): void {
            Config.user.hyprsnow = true;
        }
        function disable(): void {
            Config.user.hyprsnow = false;
        }
        function toggle(): void {
            Config.user.hyprsnow = !Config.user.hyprsnow;
        }
        function debug(): void {
            SnowCtl.debug = !SnowCtl.debug;
        }
        // drive the cursor virtually (debug/testing): poke x, y
        function poke(x: real, y: real): void {
            SnowCtl.setCursor(x + ", " + y);
        }
        function status(): string {
            return "enabled=" + Config.user.hyprsnow + " debug=" + SnowCtl.debug
                + (SnowCtl.cursorValid ? " cursor=" + Math.round(SnowCtl.cx) + "," + Math.round(SnowCtl.cy) + " v=" + Math.round(SnowCtl.cvx) + "," + Math.round(SnowCtl.cvy) : " cursor=pending");
        }
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void {
            Panels.toggle("launcher");
        }
        function open(): void {
            Panels.openLauncher("");
        }
        function close(): void {
            Panels.launcher = false;
        }
        function search(query: string): void {
            Panels.openLauncher(query);
        }
    }

    IpcHandler {
        target: "clipboard"
        function toggle(): void {
            if (Panels.launcher)
                Panels.launcher = false;
            else
                Panels.openLauncher(">");
        }
    }

    IpcHandler {
        target: "emoji"
        function toggle(): void {
            if (Panels.launcher)
                Panels.launcher = false;
            else
                Panels.openLauncher(":");
        }
    }

    IpcHandler {
        target: "dashboard"
        function toggle(): void {
            Panels.toggle("dashboard");
        }
        // home system screen network audio settings
        function tab(name: string): void {
            // resolve against the live tab list, so removing a tab can't shift these
            const wanted = String(name).toLowerCase();
            const names = Panels.dashboardTabNames.map(n => n.toLowerCase());
            let i = names.indexOf(wanted);
            if (i < 0 && wanted === "screentime")
                i = names.indexOf("screen");
            Panels.openDashboard(i < 0 ? "Home" : Panels.dashboardTabNames[i]);
        }
    }

    IpcHandler {
        target: "clock"
        function toggle(): void {
            Panels.toggle("clock");
        }
        // not `show`/`hide`: `qs ipc call` won't invoke a function named show
        function open(): void {
            Panels.show("clock");
        }
        function close(): void {
            Panels.clock = false;
        }
    }

    IpcHandler {
        target: "sidebar"
        function toggle(): void {
            Panels.toggle("sidebar");
        }
    }

    IpcHandler {
        target: "controls"
        function toggle(): void {
            Panels.toggle("controls");
        }
    }

    IpcHandler {
        target: "edit"
        function toggle(): void {
            Panels.toggle("edit");
        }
    }

    IpcHandler {
        target: "switcher"
        function toggle(): void {
            Panels.toggle("switcher");
        }
    }

    IpcHandler {
        target: "focus"
        function toggle(): void {
            Focus.toggle();
        }
        function pause(): void {
            Focus.pause();
        }
        function skip(): void {
            Focus.skip();
        }
    }

    // `theme install <url>`: curl the JSON into themes/, check it is a theme,
    // fetch the fonts the theme ships (same URL base), refresh the picker.
    // Started from the IPC handler below.
    function themeFinish(fontsOk, fontsN) {
        Themes.load();
        if (fontsOk || fontsN === 0)
            Notifs.local("Theme installed", themeDl.name + " — pick it in Settings → Theme", "brush", 1);
        else
            Notifs.local("Theme installed", themeDl.name + " — but some fonts failed to fetch", "brush", 1);
    }

    Process {
        id: themeDl
        property string name: ""
        property string urlBase: ""
        onExited: code => {
            if (code !== 0) {
                Notifs.local("Theme install failed", "Couldn't reach the URL", "alert", 1);
                return;
            }
            themeCheck.urlBase = urlBase;
            themeCheck.path = Themes.dir + "/" + name;
            themeCheck.running = true;
        }
    }

    Process {
        id: themeCheck
        property string path: ""
        property string urlBase: ""
        command: ["cat", themeCheck.path]
        stdout: StdioCollector {
            onStreamFinished: {
                let j = null;
                try {
                    j = JSON.parse(text);
                } catch (e) {}
                if (!j || typeof j !== "object" || !j.colors || !j.map) {
                    themeRm.path = themeCheck.path;
                    themeRm.running = true;
                    Notifs.local("Theme install failed", themeDl.name + " is not a theme file (needs \"colors\" and \"map\")", "alert", 1);
                    return;
                }
                // the theme's own font files, fetched from the same place as the theme
                const fonts = (j.fonts ?? []).filter(f => typeof f === "string" && f.indexOf("..") === -1 && /^[\w.-]+(\/[\w.-]+)*$/.test(f));
                if (fonts.length === 0) {
                    themeFinish(true, 0);
                    return;
                }
                const argv = ["sh", "-c", "fail=0; while [ $# -gt 1 ]; do curl -fsSL --create-dirs --max-time 20 -o \"$2\" \"$1\" || fail=1; shift 2; done; exit $fail", "sh"];
                for (const f of fonts) {
                    argv.push(themeCheck.urlBase + "/" + f);
                    argv.push(Themes.dir + "/" + f);
                }
                themeFonts.n = fonts.length;
                themeFonts.command = argv;
                themeFonts.running = true;
            }
        }
    }

    Process {
        id: themeFonts
        property int n: 0
        onExited: code => themeFinish(code === 0, n)
    }

    Process {
        id: themeRm
        property string path: ""
        command: ["rm", "-f", themeRm.path]
    }

    IpcHandler {
        target: "theme"
        function toggle(): void {
            Wallpapers.toggleMode();
        }
        function light(): void {
            Wallpapers.setMode("light");
        }
        function dark(): void {
            Wallpapers.setMode("dark");
        }
        // a theme file by name; "prism" (or the old "Dynamic") is the wallpaper palette again
        function use(name: string): void {
            Config.user.theme = name;
        }
        function cycle(): void {
            Themes.cycle();
        }
        // download a theme JSON by url; the name is the URL's basename
        function install(url: string): void {
            if (themeDl.running || themeCheck.running) {
                Notifs.local("Theme install failed", "Another install is still running", "alert", 1);
                return;
            }
            let name = String(url).split("?")[0].split("#")[0].split("/").pop() || "";
            if (!/^[\w.-]+$/.test(name)) {
                Notifs.local("Theme install failed", "The URL doesn't end with a file name", "alert", 1);
                return;
            }
            if (!name.endsWith(".json"))
                name += ".json";
            themeDl.name = name;
            themeDl.urlBase = String(url).split("?")[0].split("#")[0].replace(/\/[^/]*$/, "");
            themeDl.command = ["sh", "-c", 'curl -fsSL --max-time 20 -o "$1" "$2"', "t", Themes.dir + "/" + name, url];
            themeDl.running = true;
        }
        // remove a theme file by name; the active theme falls back to prism first
        function uninstall(name: string): void {
            const n = String(name).trim();
            if (n === "prism" || n === "Dynamic" || !/^[\w.-]+$/.test(n)) {
                Notifs.local("Theme uninstall failed", "No such theme: \"" + n + "\"", "alert", 1);
                return;
            }
            if (!Themes.files.includes(n)) {
                Notifs.local("Theme uninstall failed", n + " is not installed", "alert", 1);
                return;
            }
            if (Themes.active && Themes.selected === n)
                Config.user.theme = "prism";
            themeUninstall.name = n;
            themeUninstall.running = true;
        }
    }

    IpcHandler {
        target: "matugen"
        // the active theme's matugen (when the theme carries one): whether its
        // accent follows the wallpaper — `prism matugen set false`, `… toggle`
        function set(on: bool): void {
            Themes.setMatugen(on);
        }
        function toggle(): void {
            Themes.setMatugen(!Themes.matugenOn);
        }
    }

    Process {
        id: themeUninstall
        property string name: ""
        command: ["rm", "-f", Themes.dir + "/" + name + ".json"]
        onExited: code => {
            Themes.load();
            if (code === 0)
                Notifs.local("Theme removed", themeUninstall.name + " is gone from themes/", "delete_outline", 1);
        }
    }

    IpcHandler {
        target: "overview"
        function toggle(): void {
            Panels.toggle("overview");
        }
    }

    IpcHandler {
        target: "power"
        function toggle(): void {
            Panels.toggle("power");
        }
    }

    IpcHandler {
        target: "cheatsheet"
        function toggle(): void {
            Panels.toggle("cheatsheet");
        }
    }

    IpcHandler {
        target: "wallpaper"
        function toggle(): void {
            Panels.toggle("wallpapers");
        }
        function random(): void {
            Wallpapers.random();
        }
        function set(path: string): void {
            Wallpapers.apply(path);
        }
    }

    IpcHandler {
        target: "screenshot"
        function menu(): void {
            Panels.toggle("screenshot");
        }
        function region(): void {
            Shot.capture("region", "both", 0);
        }
        function window(): void {
            Shot.capture("window", "both", 0);
        }
        function full(): void {
            Shot.capture("full", "both", 0);
        }
    }

    IpcHandler {
        target: "record"
        function menu(): void {
            Panels.toggle("record");
        }
        function toggle(): void {
            Toggles.toggleRecording();
        }
        function region(): void {
            Toggles.startRecording("region");
        }
        function window(): void {
            Toggles.startRecording("window");
        }
        function full(): void {
            Toggles.startRecording("full");
        }
        function stop(): void {
            Toggles.stopRecording();
        }
    }

    IpcHandler {
        target: "osd"
        function volumeUp(): void {
            Audio.nudge(0.05);
        }
        function volumeDown(): void {
            Audio.nudge(-0.05);
        }
        function mute(): void {
            Audio.toggleMute();
        }
        function micMute(): void {
            Audio.toggleMic();
        }
        function brightnessUp(): void {
            Brightness.nudge(0.05);
        }
        function brightnessDown(): void {
            Brightness.nudge(-0.05);
        }
    }

    IpcHandler {
        target: "media"
        function playPause(): void {
            Media.toggle();
        }
        function next(): void {
            Media.next();
        }
        function previous(): void {
            Media.previous();
        }
    }

    IpcHandler {
        target: "toggle"
        function caffeine(): void {
            Toggles.toggleCaffeine();
        }
        function dnd(): void {
            Notifs.dnd = !Notifs.dnd;
        }
        function notes(): void {
            Toggles.toggleNotes();
        }
        function gamemode(): void {
            Toggles.toggleGameMode();
        }
        function warm(): void {
            Toggles.toggleWarm();
        }
        function easyeffects(): void {
            Toggles.toggleEasyEffects();
        }
        function sink(): void {
            Audio.cycleSink();
        }
        function profile(): void {
            Power.cycleProfile();
        }
    }

    IpcHandler {
        target: "lock"
        function lock(): void {
            Session.lock();
        }
        function preview(): void {
            Session.preview = !Session.preview;
        }
    }

    IpcHandler {
        target: "notify"
        function test(): void {
            Notifs.local("Hello from Prism ✨", "This is a <b>test</b> notification with an action.", "creation", 1, "", [{ text: "Open dashboard", run: () => Panels.openDashboard(0) }, { text: "Nice", run: () => {} }]);
        }
        function critical(): void {
            Notifs.local("Critical test", "Critical notifications stay until dismissed.", "alert", 2);
        }
        function clear(): void {
            Notifs.clear();
        }
    }
}
