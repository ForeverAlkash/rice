pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.modules.bar

// Fullscreen snow overlay, per monitor (click-through): light flakes drift
// across the whole screen and pile up on the floor line at the bottom. Lives
// on the overlay layer, so flakes pass in front of windows and the bar; the
// bar's own pills have their snow inside the bar (modules/bar/Snow.qml).
//
// !!! VERY IMPORTANT: SEASONAL — hide/remove by 2027-03-01
// (rice issue "Remove or hide the hyprsnow overlay"): set Config.user.hyprsnow
// default to false, or drop this module + the Settings row + the snow IPC.
PanelWindow {
    id: screen

    required property var modelData

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "prism-snow"
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    mask: Region {} // click-through everywhere (input region only — render unaffected)


    Item {
        id: holder

        x: 0
        y: 0
        width: screen.width
        height: screen.height

        Snow {
            x: 0
            y: 0
            width: screen.width
            height: screen.height
            visible: Config.user.hyprsnow
            density: 72 // light: fewer flakes per pixel than the bar
            tickMs: 50 // the 1080p overlay repaint is the expensive part
            ledges: [{ x: 0, w: screen.width, walled: true }]
        }
    }
}
