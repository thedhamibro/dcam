pragma ComponentBehavior: Bound

import QtQuick
import QtMultimedia
import qs.Common
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Services

// The whole window: the preview, and everything drawn over it except the controls.
Item {
    id: root

    // Height the controls take at the bottom, 0 when they are at the side.
    property real bottomReserve: 0
    readonly property real aspect: Cam.format.width / Cam.format.height
    readonly property real stretch: width / height / aspect
    // By default, fills the window when that hides at most 8% of the picture. Otherwise all of it is shown.
    readonly property bool fills: Prefs.fill === "fill" || Prefs.fill === "auto" && stretch > 0.92 && stretch < 1.087
    readonly property bool byWidth: fills ? stretch > 1 : stretch < 1
    readonly property alias picture: picture

    clip: true
    Component.onCompleted: Cam.session.videoSink = preview.videoSink

    // Calls back with a picture of what is on screen now.
    function grab(callback: var) {
        picture.grabToImage(callback, Qt.size(Math.round(picture.width / 2), Math.round(picture.height / 2)));
    }

    Item {
        id: picture
        width: Math.round(root.byWidth ? root.width : root.height * root.aspect)
        height: Math.round(root.byWidth ? root.width / root.aspect : root.height)
        x: Math.round((root.width - width) / 2)
        // Above the controls when there is room for both.
        y: Math.round(root.height - root.bottomReserve >= height ? (root.height - root.bottomReserve - height) / 2 : (root.height - height) / 2)
        opacity: Cam.session.active ? 1 : 0
        scale: Cam.session.active || Style.reduceMotion ? 1 : 1.06

        Behavior on opacity {
            NumberAnimation {
                duration: 350
                easing.type: Easing.OutCubic
            }
        }
        Behavior on scale {
            Spatial {}
        }

        VideoOutput {
            id: preview
            anchors.fill: parent
            transform: Scale {
                origin.x: preview.width / 2
                xScale: Prefs.mirror ? -1 : 1

                Behavior on xScale {
                    Spatial {}
                }
            }
        }
    }

    Item {
        anchors.fill: picture
        opacity: Prefs.grid && Cam.session.active ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            Fade {}
        }

        Repeater {
            model: 4

            Rectangle {
                required property int index
                readonly property bool upright: index < 2
                readonly property real part: (index % 2 + 1) / 3
                x: upright ? Math.round(parent.width * part) : 0
                y: upright ? 0 : Math.round(parent.height * part)
                width: upright ? 1 : parent.width
                height: upright ? parent.height : 1
                color: "#80ffffff"
            }
        }
    }

    Rectangle {
        id: blink
        anchors.fill: picture
        color: "white"
        opacity: 0
        visible: opacity > 0

        NumberAnimation {
            id: blinkOut
            target: blink
            property: "opacity"
            from: 0.7
            to: 0
            duration: 260
            easing.type: Easing.OutCubic
        }

        Connections {
            target: Cam
            function onPhotoTaken() {
                if (!Style.reduceMotion)
                    blinkOut.restart();
            }
        }
    }

    CameraProblem {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -root.bottomReserve / 2
        width: Math.min(420, parent.width - 2 * Style.spacingL)
        compact: root.height - root.bottomReserve < 320
        visible: !Cam.session.active
    }

    Countdown {
        anchors.fill: picture
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.bottomReserve + (Cam.notice || Style.reduceMotion ? Style.spacingL : 0)
        width: Math.min(noticeText.implicitWidth + 2 * Style.spacingL, parent.width - 2 * Style.spacingL)
        height: 40
        radius: 20
        color: Cam.noticeIsError ? Style.errorContainer : Style.inverseSurface
        opacity: Cam.notice ? 1 : 0

        Behavior on opacity {
            Fade {}
        }
        Behavior on anchors.bottomMargin {
            Spatial {}
        }

        StyledText {
            id: noticeText
            property string shown: ""
            anchors.centerIn: parent
            text: Cam.notice || shown
            color: Cam.noticeIsError ? Style.onErrorContainer : Style.inverseOnSurface
            // Keeps the text while the pill fades out.
            Connections {
                target: Cam
                function onNoticeChanged() {
                    if (Cam.notice)
                        noticeText.shown = Cam.notice;
                }
            }
        }
    }
}
