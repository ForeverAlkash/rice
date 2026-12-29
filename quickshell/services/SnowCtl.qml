pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.common

// Shared snow state: the debug switch for Snow.qml/SnowScreen.qml and the
// pointer tracking the flakes push against (a single hyprctl cursorpos poll
// loop, ~15 Hz — quickshell has no cursor property of its own).
Singleton {
    property bool debug: false

    property real cx: -9999
    property real cy: -9999
    property real cvx: 0
    property real cvy: 0
    property bool cursorValid: false
    property real _lastT: 0

    function setCursor(line) {
        const m = line.match(/(-?\d+),\s*(-?\d+)/);
        if (!m)
            return;
        const now = Date.now();
        const dt = Math.max(0.016, (now - _lastT) / 1000);
        const x = +m[1], y = +m[2];
        // smoothed velocity, so a jerky hand still drags the air smoothly
        cvx = 0.6 * (x - cx) / dt + 0.4 * cvx;
        cvy = 0.6 * (y - cy) / dt + 0.4 * cvy;
        cx = x;
        cy = y;
        _lastT = now;
        cursorValid = true;
    }

    Process {
        running: Config.user.hyprsnow
        command: ["sh", "-c", "while hyprctl cursorpos 2>/dev/null; do sleep 0.06; done"]
        stdout: SplitParser {
            onRead: line => SnowCtl.setCursor(line)
        }
    }
}
