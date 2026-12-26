pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Services

// Sits over the top of the preview. Holds the tools, and becomes the recording time while recording.
Rectangle {
    id: root

    readonly property bool recording: Cam.session.recording || Cam.session.finishing
    property bool sheetOpen: false
    signal sheetRequested

    readonly property bool shown: Cam.session.active && Cam.countdown === 0

    width: recording ? clock.implicitWidth + 2 * Style.spacingL : tools.implicitWidth + 8
    height: recording ? 36 : 48
    radius: height / 2
    // Nearly solid, so the icons stay readable over any picture.
    color: Style.withAlpha(Style.surfaceContainer, 0.88)
    clip: true
    opacity: shown ? 1 : 0
    visible: opacity > 0

    Behavior on width {
        Spatial {}
    }
    Behavior on height {
        Spatial {}
    }
    Behavior on opacity {
        Fade {}
    }

    Row {
        id: tools
        anchors.centerIn: parent
        spacing: Style.spacingXS
        opacity: root.recording ? 0 : 1
        visible: opacity > 0
        enabled: !root.recording

        Behavior on opacity {
            Fade {}
        }

        ToolButton {
            iconName: "timer"
            label: Prefs.timer ? Prefs.timer + "s" : ""
            on: Prefs.timer > 0
            tip: Prefs.timer ? "Timer: " + Prefs.timer + " seconds (T)" : "Timer off (T)"
            onClicked: Prefs.nextTimer()
        }

        ToolButton {
            visible: !Prefs.video
            iconName: Prefs.flash ? "flash_on" : "flash_off"
            on: Prefs.flash
            tip: "Screen flash (F)"
            onClicked: Prefs.flash = !Prefs.flash
        }

        ToolButton {
            iconName: "grid_3x3"
            on: Prefs.grid
            tip: "Grid (G)"
            onClicked: Prefs.grid = !Prefs.grid
        }

        ToolButton {
            iconName: "flip"
            on: Prefs.mirror
            tip: "Mirror the preview (M)"
            onClicked: Prefs.mirror = !Prefs.mirror
        }

        ToolButton {
            iconName: "tune"
            on: root.sheetOpen
            tip: "Image and settings (S)"
            onClicked: root.sheetRequested()
        }
    }

    Row {
        id: clock
        anchors.centerIn: parent
        spacing: Style.spacingS
        opacity: root.recording ? 1 : 0

        Behavior on opacity {
            Fade {}
        }

        Rectangle {
            id: dot
            anchors.verticalCenter: parent.verticalCenter
            width: 10
            height: 10
            radius: 5
            color: Style.error

            SequentialAnimation on opacity {
                running: Cam.session.recording && !Style.reduceMotion
                loops: Animation.Infinite
                onStopped: dot.opacity = 1

                NumberAnimation {
                    to: 0.25
                    duration: 700
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    to: 1
                    duration: 700
                    easing.type: Easing.InOutSine
                }
            }
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: {
                if (Cam.session.finishing)
                    return "Saving";
                const s = Math.floor(Cam.session.recordingMs / 1000);
                const two = n => String(n).padStart(2, "0");
                return (s >= 3600 ? Math.floor(s / 3600) + ":" : "") + two(Math.floor(s / 60) % 60) + ":" + two(s % 60);
            }
            font.weight: Font.Medium
            font.features: ({
                    "tnum": 1
                })
            color: Style.surfaceText
        }
    }
}
