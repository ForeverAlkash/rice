import QtQuick
import Quickshell
import Quickshell.Io
import qs.common
import qs.services

// `qs ipc call <target> <function> [args]` — the full list is on the repo wiki (IPC).
Scope {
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
