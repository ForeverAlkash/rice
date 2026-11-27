pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pam
import qs.common
import qs.services
import qs.widgets

// Lock screen UI, shared by the real session lock and the preview overlay.
Item {
    id: root

    property bool preview: false
    signal unlocked
    signal cancelled

    property bool busy: false
    property string error: ""
    property real reveal: 0
    // a flat theme (system24 & co) replaces the blurred wallpaper with its own
    // solid surface; prism keeps the wallpaper look untouched
    readonly property bool flat: Themes.active && Themes.flat
    readonly property color fg: flat ? Theme.fg : "white"
    Component.onCompleted: revealAnim.start()
    NumberAnimation {
        id: revealAnim
        target: root
        property: "reveal"
        from: 0
        to: 1
        duration: 1100
        easing.type: Easing.OutCubic
    }

    function submit() {
        if (busy || pw.text.length === 0)
            return;
        busy = true;
        error = "";
        // Finger and password run as separate PAM conversations so that
        // the fingerprint wait never blocks the password path.
        if (fingerOn)
            pamFinger.abort();
        pamPassword.start();
    }

    // fingerprint is opt-in (lock.fingerprint): the repo version ships
    // password-only, machines with a reader flip it in their local config
    readonly property bool fingerOn: Config.lock.fingerprint && !root.preview

    PamContext {
        id: pamFinger
        config: Config.lock.pamConfig
        // Start the conversation right away so pam_fprintd polls the
        // fingerprint sensor while the password field is still empty.
        Component.onCompleted: if (root.fingerOn)
            start()
        onPamMessage: {}
        onCompleted: result => {
            if (result === PamResult.Success) {
                root.busy = false;
                pw.text = "";
                root.unlocked();
            } else {
                // the PAM conversation only ends here if fprintd itself gave
                // up (24 h timeout, reader error) — restart immediately so
                // the print is accepted for as long as the lock screen exists
                if (root.fingerOn && !root.busy)
                    pamFinger.start();
            }
        }
        onError: err => rearmTimer.restart()
    }

    // cooldown only for real errors, so a failing reader can't spin PAM
    Timer {
        id: rearmTimer
        interval: 1000
        onTriggered: if (root.fingerOn && !root.busy)
            pamFinger.start()
    }

    PamContext {
        id: pamPassword
        config: "hyprlock-password"
        onPamMessage: {
            if (responseRequired)
                respond(pw.text);
        }
        onCompleted: result => {
            root.busy = false;
            if (result === PamResult.Success) {
                pw.text = "";
                root.unlocked();
            } else {
                root.error = "Wrong password";
                pw.text = "";
                shake.restart();
                if (root.fingerOn)
                    pamFinger.start();
            }
        }
        onError: err => {
            root.busy = false;
            root.error = "Authentication error";
            shake.restart();
            if (root.fingerOn)
                pamFinger.start();
        }
    }

    // ---- backdrop ----
    Rectangle {
        anchors.fill: parent
        color: root.flat ? Theme.surfaceContainer : "black"
    }
    // full-screen frame, the system24 "window border" look
    Rectangle {
        visible: root.flat
        anchors.fill: parent
        anchors.margins: 10
        color: "transparent"
        border.width: Theme.borderWidth
        border.color: Theme.border
    }
    Image {
        id: wall
        anchors.fill: parent
        source: root.flat ? "" : Theme.wallpaperUrl
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: 1280
        asynchronous: true
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        visible: !root.flat
        source: wall
        blurEnabled: true
        blur: root.reveal
        blurMax: 64
        brightness: -0.35 * root.reveal
        scale: 1 + 0.06 * root.reveal
    }
    Aurora {
        anchors.fill: parent
        intensity: 1
        opacity: 0.4 * root.reveal
        bg: Qt.rgba(0, 0, 0, 0)
    }

    // ---- clock ----
    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.12 + (1 - root.reveal) * -60
        opacity: root.reveal
        spacing: -10

        Item {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: t.implicitWidth
            implicitHeight: t.implicitHeight
            Text {
                id: t
                text: Qt.formatTime(clock.date, "HH:mm")
                font.family: Theme.display
                font.pixelSize: 105
                font.weight: Font.Black
                color: root.fg
                visible: false
                layer.enabled: true
                topPadding: 15
                bottomPadding: 5
                leftPadding: 12
                rightPadding: 12
            }
            Rectangle {
                id: g
                anchors.fill: t
                visible: false
                layer.enabled: true
                gradient: Gradient {
                    GradientStop { position: 0; color: Theme.accent(0) }
                    GradientStop { position: 0.5; color: Theme.accent(4) }
                    GradientStop { position: 1; color: Theme.accent(7) }
                }
            }
            MultiEffect {
                anchors.fill: t
                source: g
                autoPaddingEnabled: false
                maskEnabled: true
                maskSource: t
                maskThresholdMin: 0.3
                maskSpreadAtMin: 0.3
                shadowEnabled: true
                shadowBlur: 1
                shadowColor: Qt.rgba(0, 0, 0, 0.7)
            }
        }
        Txt {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDate(clock.date, "dddd, d MMMM").toUpperCase()
            font.pixelSize: 20
            font.weight: Font.Bold
            font.letterSpacing: 6
            color: root.fg
        }
    }

    // ---- login card ----
    ColumnLayout {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: parent.height * 0.14 - (1 - root.reveal) * 60
        opacity: root.reveal
        spacing: 16

        Avatar {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 110
            Layout.preferredHeight: 110
            ring: 4
        }
        Txt {
            Layout.alignment: Qt.AlignHCenter
            text: Config.user.name
            font.pixelSize: 22
            font.weight: Font.Black
            color: root.fg
        }

        Item {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 360
            implicitHeight: 52
            transform: Translate { id: shakeT }

            InputField {
                id: pw
                anchors.fill: parent
                password: true
                icon: root.busy ? "loading" : "lock"
                placeholder: root.preview ? "Preview — Esc to close" : "Password"
                accent: root.error !== "" ? Theme.error : Theme.accent(0)
                radius: Theme.rad(26)
                color: root.flat ? Theme.alpha(Theme.fg, 0.08) : Qt.rgba(0, 0, 0, 0.45)
                fontSize: 16
                onAccepted: root.submit()
                onEscaped: if (root.preview) root.cancelled()
                Component.onCompleted: focusInput()
            }

            SequentialAnimation {
                id: shake
                loops: 2
                NumberAnimation { target: shakeT; property: "x"; to: -14; duration: 50 }
                NumberAnimation { target: shakeT; property: "x"; to: 14; duration: 90 }
                NumberAnimation { target: shakeT; property: "x"; to: 0; duration: 50 }
            }
        }

        Txt {
            Layout.alignment: Qt.AlignHCenter
            text: root.error !== "" ? root.error : (root.busy ? "Checking…" : "Enter to unlock")
            color: root.error !== "" ? Theme.error : (root.flat ? Theme.fgDim : Qt.rgba(1, 1, 1, 0.6))
            font.pixelSize: 12
        }
    }

    // ---- bottom strip: battery, weather, media ----
    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 30
        opacity: root.reveal * 0.9
        spacing: 18

        RowLayout {
            spacing: 6
            Icon {
                icon: Power.icon
                color: Theme.accent(3)
            }
            Txt {
                text: Power.percent + "%"
                color: root.fg
            }
            Icon {
                visible: Weather.ready
                icon: Weather.icon
                color: Weather.tint
            }
            Txt {
                visible: Weather.ready
                text: Weather.tempText + " " + Weather.desc
                color: root.fg
            }
        }
        Item { Layout.fillWidth: true }
        RowLayout {
            visible: Media.hasPlayer
            spacing: 10
            Txt {
                text: Media.title + (Media.artist ? " — " + Media.artist : "")
                color: root.fg
                Layout.maximumWidth: 420
            }
            IconBtn {
                icon: "skip_previous"
                size: 32
                iconColor: root.fg
                onClicked: Media.previous()
            }
            IconBtn {
                icon: Media.playing ? "pause" : "play"
                size: 38
                active: true
                accent: Theme.accent(0)
                onClicked: Media.toggle()
            }
            IconBtn {
                icon: "skip_next"
                size: 32
                iconColor: root.fg
                onClicked: Media.next()
            }
        }
    }

    Txt {
        visible: root.preview
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 24
        text: "PREVIEW · Esc or click here to close"
        font.weight: Font.Black
        color: Theme.accent(2)
        TapHandler {
            onTapped: root.cancelled()
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
}
