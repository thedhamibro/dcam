pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Services

// Ring with a core that shows what a press does: disc for a photo, red dot to record, stop square on it to stop, X to cancel.
StyledButton {
    id: root

    readonly property bool recording: Cam.session.recording
    readonly property bool counting: Cam.countdown > 0
    property real size: 80
    readonly property real coreSize: size * (counting ? 0.65 : Prefs.video && !recording ? 0.65 : 0.775)

    implicitWidth: size
    implicitHeight: size
    radius: size / 2
    // Backing, so the ring stays visible over a bright picture.
    color: Style.withAlpha(Style.surfaceContainer, 0.6)
    border.width: 4
    border.color: !Cam.session.active ? Style.onSurface_12 : recording ? Style.error : Style.primary
    enabled: Cam.session.active && !Cam.session.finishing
    focusPolicy: Qt.TabFocus
    scale: pressed ? 0.94 : 1
    onClicked: Cam.shutter()

    Accessible.role: Accessible.Button
    Accessible.name: counting ? "Cancel timer" : recording ? "Stop recording" : Prefs.video ? "Start recording" : "Take photo"

    Behavior on scale {
        Spatial {
            fast: true
        }
    }
    Behavior on border.color {
        DColorAnim {}
    }

    FocusRing {
        visible: root.visualFocus
        anchors.margins: -4
        radius: root.radius + 4
    }

    Rectangle {
        anchors.centerIn: parent
        width: root.coreSize
        height: root.coreSize
        radius: width / 2
        scale: root.pressed ? 0.84 : root.hovered ? 1.04 : 1
        color: !Cam.session.active ? Style.onSurface_12 : root.counting ? Style.secondaryContainer : Prefs.video ? Style.error : Style.primary

        Behavior on width {
            Spatial {}
        }
        Behavior on height {
            Spatial {}
        }
        Behavior on scale {
            Spatial {
                fast: true
            }
        }
        Behavior on color {
            DColorAnim {}
        }

        // Stop square. It pops in on the dot, so no shape has to turn into another.
        Rectangle {
            anchors.centerIn: parent
            width: Math.round(root.size * 0.29)
            height: width
            radius: width * 0.24
            color: "white"
            opacity: root.recording ? 1 : 0
            scale: root.recording ? 1 : 0.5

            Behavior on opacity {
                Fade {}
            }
            Behavior on scale {
                Spatial {
                    fast: true
                }
            }
        }

        DIcon {
            anchors.centerIn: parent
            name: "close"
            size: 28
            color: Style.onSecondaryContainer
            opacity: root.counting ? 1 : 0

            Behavior on opacity {
                Fade {}
            }
        }
    }
}
