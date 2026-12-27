pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.common

// hyprsnow: the falling-snow overlay — a standalone Wayland layer client in
// ~/.local/bin, not part of the shell. Hyprland's autostart spawns it at login;
// the Settings toggle just spawns or kills it. `running` is kept honest with a
// probe, so a crash or a manual kill shows up in the row within a few seconds.
//
// !!! VERY IMPORTANT: SEASONAL FEATURE — remove or hide it by 2027-03-01
// (rice issue: "Remove or hide the hyprsnow overlay"). Hiding = default
// Config.user.hyprsnow to false or hide the Settings row; full removal =
// this file, the toggle row, the IPC target, hypr/hyprsnow.lua and the
// autostart line in hypr/hyprland.lua.
Singleton {
    id: root

    property bool installed: false
    property bool running: false

    function apply() {
        if (!root.installed)
            return;
        // the guard inside matters: Hyprland's autostart may have spawned snow
        // already, and a config reload must never double it
        if (Config.user.hyprsnow)
            Quickshell.execDetached(["sh", "-c", "pgrep -x hyprsnow >/dev/null || \"$HOME/.local/bin/hyprsnow\""]);
        else
            Quickshell.execDetached(["pkill", "-x", "hyprsnow"]);
        confirm.restart();
    }

    // ~/.local/bin/hyprsnow exists?
    Process {
        id: installer
        running: true
        command: ["sh", "-c", "test -x \"$HOME/.local/bin/hyprsnow\""]
        onExited: code => root.installed = code === 0
    }

    Process {
        id: probe
        command: ["pgrep", "-x", "hyprsnow"]
        onExited: code => root.running = code === 0
    }
    // keep `running` honest AND reconcile intent with reality: config load sets
    // no change signal when the key is missing, crashes leave snow dead — the
    // tick fixes both (spawn is guarded, so no doubles)
    Timer {
        interval: 10000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            probe.running = true;
            if (root.installed && Config.user.hyprsnow && !root.running)
                root.apply();
        }
    }
    // right after an apply(), so the row doesn't wait for the slow probe
    Timer {
        id: confirm
        interval: 1200
        onTriggered: probe.running = true
    }

    // the persisted value arrives with the config load — sync the process to it
    Connections {
        target: Config.user
        function onHyprsnowChanged() {
            root.apply();
        }
    }
}
