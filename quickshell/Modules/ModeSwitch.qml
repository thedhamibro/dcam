pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Services

// Photo and Video, with a highlight that slides between them. Icons only when vertical.
Rectangle {
    id: root

    property bool vertical: false
    readonly property var modes: [
        {
            "id": "photo",
            "label": "Photo",
            "icon": "photo_camera"
        },
        {
            "id": "video",
            "label": "Video",
            "icon": "videocam"
        }
    ]
    readonly property int index: Prefs.video ? 1 : 0
    readonly property real cellWidth: vertical ? 48 : 104
    readonly property real cellHeightBar: 36
    readonly property real cellHeight: vertical ? 48 : cellHeightBar

    implicitWidth: (vertical ? 1 : 2) * cellWidth + 8
    implicitHeight: (vertical ? 2 : 1) * cellHeight + 8
    radius: Math.min(width, height) / 2
    color: Style.withAlpha(Style.surfaceContainer, 0.88)
    enabled: !Cam.session.recording && !Cam.session.finishing && Cam.countdown === 0

    // Only the contents fade when disabled. The backing stays, so it reads over a bright picture.
    property real contentOpacity: enabled ? 1 : 0.4

    Behavior on contentOpacity {
        Fade {}
    }

    Rectangle {
        x: 4 + (root.vertical ? 0 : root.index * root.cellWidth)
        y: 4 + (root.vertical ? root.index * root.cellHeight : 0)
        width: root.cellWidth
        height: root.cellHeight
        radius: Math.min(width, height) / 2
        color: Style.secondaryContainer
        opacity: root.contentOpacity

        Behavior on x {
            Spatial {}
        }
        Behavior on y {
            Spatial {}
        }
    }

    Repeater {
        model: root.modes

        StyledButton {
            id: cell

            required property int index
            required property var modelData
            readonly property bool current: index === root.index
            readonly property color ink: current ? Style.onSecondaryContainer : Style.surfaceVariantText

            x: 4 + (root.vertical ? 0 : index * root.cellWidth)
            y: 4 + (root.vertical ? index * root.cellHeight : 0)
            width: root.cellWidth
            height: root.cellHeight
            radius: Math.min(width, height) / 2
            color: "transparent"
            opacity: root.contentOpacity
            focusPolicy: Qt.TabFocus
            onClicked: Prefs.mode = modelData.id

            Accessible.role: Accessible.RadioButton
            Accessible.name: modelData.label
            Accessible.checked: current

            Row {
                anchors.centerIn: parent
                spacing: Style.spacingS

                DIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: cell.modelData.icon
                    size: 20
                    filled: cell.current
                    color: cell.ink
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !root.vertical
                    text: cell.modelData.label
                    font.weight: Font.Medium
                    color: cell.ink
                }
            }

            StateLayer {
                control: cell
                stateColor: cell.ink
                tooltipText: root.vertical ? cell.modelData.label : null
                tooltipSide: "left"
            }

            FocusRing {
                visible: cell.visualFocus
                radius: cell.radius
            }
        }
    }
}
