import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.services
import qs.widgets

// The mini pill: a small fixed badge under the bar's right corner showing
// whatever the clock is doing (timer countdown, stopwatch, time). No drag —
// expand it into the clock panel instead.
PanelWindow {
    id: win

    screen: Panels.focusedScreen
    visible: Chrono.d.win.mini && !Panels.clock && !Panels.capturing
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "prism-clock-pill"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors.top: true
    anchors.left: true
    // centered, right under the main island
    margins.top: Config.bar.height + Config.bar.margin
    margins.left: (win.screen?.width ?? 1920) / 2 - implicitWidth / 2
    implicitWidth: Themes.m("pillWidth", 270)
    implicitHeight: Themes.m("pillHeight", 60)

    Rectangle {
        anchors.fill: parent
        radius: Theme.rad(height / 2)
        gradient: TintGradient { alpha: 1; amount: 0.12; orientation: Gradient.Vertical }
        border.width: Theme.borderWidth
        border.color: Theme.borderColor(Theme.alpha(Theme.grad1, Chrono.ringing ? 0.8 : 0.3))

        ClockMini {
            anchors.fill: parent
        }
    }
}
