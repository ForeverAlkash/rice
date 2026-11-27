import QtQuick
import qs.common
import qs.services
import qs.widgets

// Plasma orb that wobbles with the music. Click: launcher, right-click: dashboard.
Item {
    id: root

    implicitWidth: 34
    implicitHeight: 34

    Orb {
        anchors.centerIn: parent
        visible: !Themes.squared
        width: ma.containsMouse ? 38 : 32
        height: width
        level: Math.min(1, Cava.bass * 1.4)
        Behavior on width { NumAnim { duration: Motion.normal; easing.bezierCurve: Motion.spatialFast } }
    }

    // square-cornered themes: a plain button instead of the orb
    Rectangle {
        anchors.centerIn: parent
        visible: Themes.squared
        width: ma.containsMouse ? 28 : 26
        height: width
        radius: Theme.rad(4)
        color: Theme.alpha(Theme.primary, ma.containsMouse ? 0.24 : 0.12)
        border.width: Theme.borderWidth
        border.color: ma.containsMouse ? Theme.borderHover : Theme.border
        Behavior on width { NumAnim { duration: Motion.normal; easing.bezierCurve: Motion.spatialFast } }
        Behavior on color { ColAnim { duration: Motion.fast } }
        Icon {
            anchors.centerIn: parent
            icon: "console_line"
            size: 15
            color: Theme.primary
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                Panels.toggle("dashboard");
            else if (mouse.button === Qt.MiddleButton)
                Panels.toggle("overview");
            else
                Panels.toggle("launcher");
        }
    }

    Tip {
        text: "Launcher · right-click dashboard · middle overview"
        show: ma.containsMouse
    }

    Component.onCompleted: Cava.consumers++
    Component.onDestruction: Cava.consumers--
}
