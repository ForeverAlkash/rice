pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services
import qs.widgets

// Live settings, written straight to ~/.config/quickshell/config.json.
Item {
    id: root

    property bool active: false
    // the slide-down theme picker under the Theme row
    property bool themeOpen: false
    // pick up theme files added since, and re-read the selected one
    onActiveChanged: if (active) {
        Themes.load();
        Themes.refresh();
    }

    component SettingRow: RowLayout {
        id: r
        property string icon
        property string title
        property string sub
        property bool checked
        property int accentIndex: 0
        signal toggled(bool v)
        Layout.fillWidth: true
        spacing: 12
        Rectangle {
            implicitWidth: 34
            implicitHeight: 34
            radius: Theme.rad(11)
            color: Theme.alpha(Theme.primary, 0.16)
            Icon {
                anchors.centerIn: parent
                icon: r.icon
                size: 17
                color: Theme.primary
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Txt {
                Layout.fillWidth: true
                text: r.title
                font.weight: Font.DemiBold
            }
            Txt {
                Layout.fillWidth: true
                visible: r.sub !== ""
                text: r.sub
                font.pixelSize: 11
                color: Theme.fgDim
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
        StyledSwitch {
            checked: r.checked
            accent: Theme.primary
            onToggled: v => r.toggled(v)
        }
    }

    // minutes stepper for one idle stage (0 = never)
    component IdleStep: RowLayout {
        id: st
        property string icon
        property string title
        property int seconds
        property int maxMinutes: 60
        signal picked(int seconds)
        readonly property int minutes: Math.round(seconds / 60)
        Layout.fillWidth: true
        spacing: 10
        Icon {
            icon: st.icon
            size: 16
            color: Theme.primary
            Layout.leftMargin: 9
        }
        Txt {
            Layout.fillWidth: true
            text: st.title
        }
        IconBtn {
            icon: "minus"
            size: 28
            idleColor: Theme.alpha(Theme.fg, 0.08)
            onClicked: st.picked(Math.max(0, st.minutes - 1) * 60)
        }
        Txt {
            Layout.preferredWidth: 44
            horizontalAlignment: Text.AlignHCenter
            text: st.minutes > 0 ? st.minutes + "m" : "never"
            font.pixelSize: 14
            font.weight: Font.Black
            font.family: Theme.mono
            color: st.minutes > 0 ? Theme.primary : Theme.fgDim
        }
        IconBtn {
            icon: "plus"
            size: 28
            idleColor: Theme.alpha(Theme.fg, 0.08)
            onClicked: st.picked(Math.min(st.maxMinutes, st.minutes + 1) * 60)
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 14

        Card {
            Layout.fillWidth: true
            Layout.fillHeight: true
            shown: root.active
            Flickable {
                anchors.fill: parent
                anchors.margins: 18
                contentHeight: col1.implicitHeight
                clip: true
                ColumnLayout {
                    id: col1
                    width: parent.width
                    spacing: 14
                    SettingRow {
                        visible: HyprSnow.installed
                        icon: "snowflake"
                        title: "Enable hyprsnow ❄️🎅"
                        sub: "Falling snow over the desktop — drifts over the bar, piles up on windows"
                        checked: Config.user.hyprsnow
                        onToggled: v => Config.user.hyprsnow = v
                    }
                    SectionTitle {
                        icon: "palette"
                        text: "Look & motion"
                        accent: Theme.primary
                    }
                    // matugen scheme for the whole system
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Rectangle {
                            implicitWidth: 34
                            implicitHeight: 34
                            radius: Theme.rad(11)
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: Theme.grad1 }
                                GradientStop { position: 1; color: Theme.grad2 }
                            }
                            Icon {
                                anchors.centerIn: parent
                                icon: "palette"
                                size: 17
                                color: Theme.on(Theme.grad1)
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Txt {
                                text: "Colour scheme"
                                font.weight: Font.DemiBold
                            }
                            Txt {
                                Layout.fillWidth: true
                                text: "How punchy matugen makes your wallpaper's colours (whole system)"
                                font.pixelSize: 11
                                color: Theme.fgDim
                                wrapMode: Text.Wrap
                                elide: Text.ElideNone
                            }
                        }
                        Btn {
                            readonly property var schemes: ["", "scheme-vibrant", "scheme-expressive", "scheme-fidelity", "scheme-content"]
                            text: Config.wallpaper.scheme === "" ? "default" : Config.wallpaper.scheme.replace("scheme-", "")
                            filled: false
                            implicitHeight: 30
                            fontSize: 11
                            onClicked: Config.wallpaper.scheme = schemes[(schemes.indexOf(Config.wallpaper.scheme) + 1) % schemes.length]
                        }
                        Btn {
                            text: "Apply"
                            accent: Theme.grad1
                            implicitHeight: 30
                            fontSize: 11
                            onClicked: Wallpapers.setMode(Config.wallpaper.mode)
                        }
                    }
                    // the look: prism takes its colours from the wallpaper, a
                    // theme file brings its own
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Rectangle {
                            implicitWidth: 34
                            implicitHeight: 34
                            radius: Theme.rad(11)
                            color: Theme.alpha(Theme.primary, 0.16)
                            Icon {
                                anchors.centerIn: parent
                                icon: "brush"
                                size: 17
                                color: Theme.primary
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Txt {
                                text: "Theme"
                                font.weight: Font.DemiBold
                            }
                            Txt {
                                Layout.fillWidth: true
                                text: "prism follows the wallpaper · other themes are .json files in themes/"
                                font.pixelSize: 11
                                color: Theme.fgDim
                                wrapMode: Text.Wrap
                                elide: Text.ElideNone
                            }
                        }
                        Btn {
                            text: Themes.active ? Themes.selected : "prism"
                            icon: "chevron_down"
                            filled: false
                            implicitHeight: 30
                            fontSize: 11
                            onClicked: root.themeOpen = !root.themeOpen
                        }
                    }
                    // the theme list, slid out under the row; lives in a
                    // zero-height wrapper so the list rhythm survives closing
                    Item {
                        clip: true
                        Layout.fillWidth: true
                        Layout.preferredHeight: h
                        property real h: root.themeOpen ? themeList.implicitHeight + 4 : 0
                        Behavior on h { NumAnim { duration: Motion.fast; easing.bezierCurve: Motion.spatialFast } }

                        Column {
                            id: themeList
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.leftMargin: 44
                            anchors.right: parent.right
                            spacing: 6
                            opacity: root.themeOpen ? 1 : 0
                            Behavior on opacity { NumAnim { duration: Motion.fast } }

                            Repeater {
                                model: Themes.names
                                delegate: Rectangle {
                                    id: entry
                                    required property string modelData
                                    readonly property bool picked: Themes.active ? Themes.selected === modelData : modelData === "prism"

                                    width: parent.width
                                    height: 34
                                    radius: Theme.rad(11)
                                    color: picked ? Theme.alpha(Theme.primary, 0.16) : "transparent"

                                    // prism gets the live wallpaper gradient, files a neutral chip
                                    Rectangle {
                                        width: 16
                                        height: 16
                                        radius: Theme.rad(8)
                                        anchors.left: parent.left
                                        anchors.leftMargin: 10
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: entry.modelData === "prism" ? "transparent" : Theme.alpha(Theme.fg, 0.14)
                                        Rectangle {
                                            visible: entry.modelData === "prism"
                                            anchors.fill: parent
                                            radius: parent.radius
                                            gradient: Gradient {
                                                orientation: Gradient.Horizontal
                                                GradientStop { position: 0; color: Theme.grad1 }
                                                GradientStop { position: 1; color: Theme.grad2 }
                                            }
                                        }
                                    }
                                    Txt {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 34
                                        anchors.right: parent.right
                                        anchors.rightMargin: 34
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: entry.modelData
                                        font.weight: entry.picked ? Font.DemiBold : Font.Medium
                                        font.family: entry.modelData === "prism" ? Theme.font : Theme.mono
                                        elide: Text.ElideRight
                                        color: entry.picked ? Theme.primary : Theme.fg
                                    }
                                    Icon {
                                        visible: entry.picked
                                        anchors.right: parent.right
                                        anchors.rightMargin: 10
                                        anchors.verticalCenter: parent.verticalCenter
                                        icon: "check"
                                        size: 15
                                        color: Theme.primary
                                    }
                                    Interactive {
                                        radius: Theme.rad(11)
                                        onClicked: {
                                            Config.user.theme = entry.modelData;
                                            root.themeOpen = false;
                                        }
                                    }
                                }
                            }
                        }
                    }
                    // a theme that carries matugen: off, and its accent stops
                    // following the wallpaper. Themes without one show no switch
                    SettingRow {
                        visible: Themes.themeMatugen
                        icon: "palette"
                        title: "Matugen"
                        sub: "The theme's accent follows the wallpaper's dominant colour"
                        checked: Config.user.matugen
                        onToggled: v => Themes.setMatugen(v)
                    }
                    SettingRow {
                        icon: "gamepad_variant"
                        title: "Auto game mode"
                        sub: "A fullscreen app enables game mode and mutes notifications"
                        checked: Config.user.autoGameMode
                        onToggled: v => Config.user.autoGameMode = v
                    }
                    SettingRow {
                        icon: "motion_play"
                        title: "Ambient motion"
                        sub: "Flowing borders, aurora, plasma orb (≈30 fps)"
                        checked: Config.fx.ambient
                        accentIndex: 1
                        onToggled: v => Config.fx.ambient = v
                    }
                    SettingRow {
                        icon: "battery_heart_variant"
                        title: "Ambient motion on battery"
                        checked: Config.fx.ambientOnBattery
                        accentIndex: 2
                        onToggled: v => Config.fx.ambientOnBattery = v
                    }
                    SettingRow {
                        icon: "rounded_corner"
                        title: "Rounded screen corners"
                        checked: Config.fx.corners
                        accentIndex: 3
                        onToggled: v => Config.fx.corners = v
                    }
                    SettingRow {
                        icon: "gesture_tap"
                        title: "Hot corner"
                        sub: "Top-left corner opens the overview"
                        checked: Config.fx.hotCorner
                        accentIndex: 4
                        onToggled: v => Config.fx.hotCorner = v
                    }
                    SectionTitle {
                        icon: "dock_top"
                        text: "Bar"
                        accent: Theme.primary
                    }
                    SettingRow {
                        icon: "chart_donut"
                        title: "CPU / RAM / temp rings"
                        checked: Config.bar.showStats
                        accentIndex: 5
                        onToggled: v => Config.bar.showStats = v
                    }
                    SettingRow {
                        icon: "format_title"
                        title: "Window title"
                        checked: Config.bar.showTitle
                        accentIndex: 6
                        onToggled: v => Config.bar.showTitle = v
                    }
                    SettingRow {
                        icon: "apps"
                        title: "App icons in workspaces"
                        checked: Config.bar.workspaceIcons
                        accentIndex: 7
                        onToggled: v => Config.bar.workspaceIcons = v
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Txt {
                                text: "Workspaces always shown"
                                font.weight: Font.DemiBold
                            }
                            Txt {
                                Layout.fillWidth: true
                                text: "Higher ones appear only while they have windows"
                                font.pixelSize: 11
                                color: Theme.fgDim
                            }
                        }
                        IconBtn {
                            icon: "minus"
                            size: 30
                            idleColor: Theme.alpha(Theme.fg, 0.08)
                            onClicked: Config.bar.workspaces = Math.max(1, Config.bar.workspaces - 1)
                        }
                        Txt {
                            text: Config.bar.workspaces
                            font.pixelSize: 18
                            font.weight: Font.Black
                            font.family: Theme.mono
                            color: Theme.primary
                            Layout.minimumWidth: 26
                            horizontalAlignment: Text.AlignHCenter
                        }
                        IconBtn {
                            icon: "plus"
                            size: 30
                            idleColor: Theme.alpha(Theme.fg, 0.08)
                            onClicked: Config.bar.workspaces = Math.min(10, Config.bar.workspaces + 1)
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Txt {
                            text: "Bar opacity"
                            Layout.preferredWidth: 120
                        }
                        StyledSlider {
                            Layout.fillWidth: true
                            value: Config.bar.opacity
                            accent: Theme.primary
                            accent2: Theme.primary
                            onMoved: v => Config.bar.opacity = Math.round(Utils.clamp(v, 0.3, 1) * 100) / 100
                        }
                    }
                }
            }
        }

        Card {
            Layout.fillWidth: true
            Layout.fillHeight: true
            shown: root.active
            delay: 80
            Flickable {
                anchors.fill: parent
                anchors.margins: 18
                contentHeight: col2.implicitHeight
                clip: true
                ColumnLayout {
                    id: col2
                    width: parent.width
                    spacing: 14
                    SectionTitle {
                        icon: "monitor"
                        text: "Desktop & system"
                        accent: Theme.primary
                    }
                    SettingRow {
                        icon: "dock_left"
                        title: "Left drawer"
                        sub: "Pull controls out from the left screen edge"
                        checked: Config.drawers.left
                        accentIndex: 2
                        onToggled: v => Config.drawers.left = v
                    }
                    SettingRow {
                        icon: "dock_right"
                        title: "Right drawer"
                        sub: "Pull notifications + calendar out from the right edge"
                        checked: Config.drawers.right
                        accentIndex: 3
                        onToggled: v => Config.drawers.right = v
                    }
                    SettingRow {
                        icon: "cursor_default_click"
                        title: "Open drawers on hover"
                        sub: "Rest the pointer on the edge instead of dragging"
                        checked: Config.drawers.hoverOpen
                        accentIndex: 4
                        onToggled: v => Config.drawers.hoverOpen = v
                    }
                    SettingRow {
                        icon: "bell_badge"
                        title: "Notification daemon"
                        sub: Notifs.foreignDaemon ? "swaync is running — stop it so Prism can take over" : "Prism handles org.freedesktop.Notifications"
                        checked: Config.notifications.server
                        accentIndex: 4
                        onToggled: v => Config.notifications.server = v
                    }
                    SettingRow {
                        icon: "eye_outline"
                        title: "Eye-break reminder"
                        sub: "Nudge to look away for 20 s after " + Config.breaks.everyMinutes + " min of use (idle time resets it)"
                        checked: Config.breaks.eyeReminder
                        accentIndex: 1
                        onToggled: v => Config.breaks.eyeReminder = v
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Txt {
                                text: "Focus timer"
                                font.weight: Font.DemiBold
                            }
                            Txt {
                                Layout.fillWidth: true
                                text: Config.focus.breakMinutes + " min breaks · DND " + (Config.focus.silence ? "on" : "off")
                                font.pixelSize: 11
                                color: Theme.fgDim
                            }
                        }
                        IconBtn {
                            icon: "minus"
                            size: 30
                            idleColor: Theme.alpha(Theme.fg, 0.08)
                            onClicked: Config.focus.workMinutes = Math.max(5, Config.focus.workMinutes - 5)
                        }
                        Txt {
                            text: Config.focus.workMinutes + "m"
                            font.pixelSize: 16
                            font.weight: Font.Black
                            font.family: Theme.mono
                            color: Theme.primary
                        }
                        IconBtn {
                            icon: "plus"
                            size: 30
                            idleColor: Theme.alpha(Theme.fg, 0.08)
                            onClicked: Config.focus.workMinutes = Math.min(90, Config.focus.workMinutes + 5)
                        }
                    }
                    SettingRow {
                        icon: "sleep"
                        title: "Idle: dim, lock, screens off"
                        sub: Idle.hypridleRunning ? "hypridle is running, so it's in charge — stop it to use this" : "Media playing, caffeine and fullscreen video keep the screen awake"
                        checked: Config.idle.enabled
                        accentIndex: 6
                        onToggled: v => Config.idle.enabled = v
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: Config.idle.enabled
                        spacing: 4
                        IdleStep {
                            icon: "brightness_5"
                            title: "Dim the screen after"
                            seconds: Config.idle.dimAfter
                            onPicked: v => Config.idle.dimAfter = v
                        }
                        IdleStep {
                            icon: "lock_outline"
                            title: "Lock after"
                            seconds: Config.idle.lockAfter
                            onPicked: v => Config.idle.lockAfter = v
                        }
                        IdleStep {
                            icon: "monitor_off"
                            title: "Turn screens off after"
                            seconds: Config.idle.screenOffAfter
                            onPicked: v => Config.idle.screenOffAfter = v
                        }
                        IdleStep {
                            icon: "power_sleep"
                            title: "Suspend after"
                            seconds: Config.idle.suspendAfter
                            maxMinutes: 180
                            onPicked: v => Config.idle.suspendAfter = v
                        }
                    }
                    SettingRow {
                        visible: Config.idle.enabled
                        icon: "music"
                        title: "Playing media counts as use"
                        sub: "Music or a video playing anywhere keeps the screen on (like the screen-time tracker)"
                        checked: Config.idle.mediaKeepsAwake
                        accentIndex: 6
                        onToggled: v => Config.idle.mediaKeepsAwake = v
                    }
                    SettingRow {
                        visible: Config.idle.enabled
                        icon: "lock_clock"
                        title: "Lock before sleeping"
                        sub: "Lid closed or suspend: the lock screen is up before the laptop sleeps"
                        checked: Config.idle.lockBeforeSleep
                        accentIndex: 6
                        onToggled: v => Config.idle.lockBeforeSleep = v
                    }
                    SettingRow {
                        icon: "lock"
                        title: "Prism lock screen"
                        sub: "Use the Quickshell lock for `qs ipc call lock lock` instead of hyprlock. Preview it first."
                        checked: Config.lock.enabled
                        accentIndex: 5
                        onToggled: v => Config.lock.enabled = v
                    }
                    SettingRow {
                        icon: "shield_lock"
                        title: "Polkit agent"
                        sub: "Replace hyprpolkitagent (stop it first)"
                        checked: Config.polkit.enabled
                        accentIndex: 6
                        onToggled: v => Config.polkit.enabled = v
                    }
                    // weather location (wttr.in); empty = guess from IP
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Rectangle {
                            implicitWidth: 34
                            implicitHeight: 34
                            radius: Theme.rad(11)
                            color: Theme.alpha(Theme.primary, 0.16)
                            Icon {
                                anchors.centerIn: parent
                                icon: "map_marker"
                                size: 17
                                color: Theme.primary
                            }
                        }
                        InputField {
                            id: locField
                            Layout.fillWidth: true
                            implicitHeight: 38
                            icon: ""
                            fontSize: 13
                            accent: Theme.accent(1)
                            placeholder: "Weather location, e.g. Bhopal (empty = auto)"
                            text: Config.weather.location
                            onAccepted: {
                                Config.weather.location = locField.text.trim();
                                Weather.refresh();
                            }
                        }
                        Btn {
                            text: "Set"
                            accent: Theme.accent(1)
                            implicitHeight: 34
                            onClicked: {
                                Config.weather.location = locField.text.trim();
                                Weather.refresh();
                            }
                        }
                    }
                    SettingRow {
                        icon: "temperature_fahrenheit"
                        title: "Fahrenheit"
                        checked: Config.weather.fahrenheit
                        accentIndex: 7
                        onToggled: v => {
                            Config.weather.fahrenheit = v;
                            Weather.refresh();
                        }
                    }
                    SectionTitle {
                        icon: "lightning_bolt"
                        text: "Actions"
                        accent: Theme.primary
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 8
                        Btn {
                            icon: "lock_open_variant"
                            text: "Preview lock screen"
                            accent: Theme.primary
                            onClicked: {
                                Panels.dashboard = false;
                                Session.preview = true;
                            }
                        }
                        Btn {
                            icon: "bell_ring"
                            text: "Test notification"
                            accent: Theme.primary
                            onClicked: Notifs.local("Hello from Prism ✨", "Notifications look like this.", "creation", 1, "", [{ text: "Nice", run: () => {} }])
                        }
                        Btn {
                            icon: "image_multiple"
                            text: Wallpapers.thumbing ? "Thumbnailing…" : "Build thumbnails"
                            accent: Theme.accent(1)
                            onClicked: {
                                Wallpapers.load();
                            }
                        }
                        Btn {
                            icon: "folder_open"
                            text: "Themes folder"
                            filled: false
                            onClicked: Quickshell.execDetached(["sh", "-c", "mkdir -p \"$1\"; exec \"$2\" \"$1\"", "t", Themes.dir, Config.apps.files])
                        }
                        Btn {
                            icon: "code_json"
                            text: "Edit config.json"
                            filled: false
                            onClicked: Quickshell.execDetached([Config.apps.editor, Config.shellDir + "/config.json"])
                        }
                        Btn {
                            icon: "refresh"
                            text: "Reload shell"
                            filled: false
                            onClicked: Quickshell.reload(true)
                        }
                    }
                }
            }
        }
    }
}
