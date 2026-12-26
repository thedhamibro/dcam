pragma ComponentBehavior: Bound

import QtQuick
import QtMultimedia
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Services

// The preview and everything drawn over it.
ClippingRectangle {
    id: root

    radius: 28
    color: Style.surfaceContainer
    Component.onCompleted: Cam.session.videoSink = preview.videoSink

    // Calls back with a picture of what is on screen now.
    function grab(callback: var) {
        picture.grabToImage(callback, Qt.size(Math.round(width / 2), Math.round(height / 2)));
    }

    Item {
        id: picture
        anchors.fill: parent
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
        anchors.fill: parent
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
        anchors.fill: parent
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
        width: Math.min(420, parent.width - 2 * Style.spacingL)
        compact: parent.height < 260
        visible: !Cam.session.active
    }

    StagePill {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Style.spacingM
    }

    Countdown {
        anchors.fill: parent
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Cam.notice || Style.reduceMotion ? Style.spacingL : 0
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
