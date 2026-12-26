pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Services

FloatingWindow {
    id: window

    title: "Camera"
    implicitWidth: 960
    implicitHeight: 580
    minimumSize: Qt.size(400, 440)
    color: Style.surface

    onClosed: Cam.quit()
    Component.onCompleted: Cam.open()

    FloatingWindowControls {
        id: windowControls
        targetWindow: window
    }

    FocusScope {
        id: root
        anchors.fill: parent
        focus: true

        readonly property real gap: Style.spacingL
        readonly property real barHeight: 160
        readonly property real railWidth: 112
        readonly property real aspect: Cam.format.width / Cam.format.height
        // Controls go wherever they leave the bigger picture.
        readonly property real widthWithBar: Math.min(width - 2 * gap, (height - header.height - barHeight) * aspect)
        readonly property real widthWithRail: Math.min(width - gap - railWidth, (height - header.height - gap) * aspect)
        readonly property bool rail: widthWithRail > widthWithBar

        Keys.onPressed: event => {
            if (event.modifiers & ~(Qt.KeypadModifier | Qt.ShiftModifier))
                return;
            event.accepted = true;
            if (event.isAutoRepeat)
                return;
            switch (event.key) {
            case Qt.Key_Space:
            case Qt.Key_Return:
            case Qt.Key_Enter:
                Cam.shutter();
                break;
            case Qt.Key_V:
                if (!Cam.session.recording && Cam.countdown === 0)
                    Prefs.toggleMode();
                break;
            case Qt.Key_T:
                Prefs.nextTimer();
                break;
            case Qt.Key_F:
                Prefs.flash = !Prefs.flash;
                break;
            case Qt.Key_G:
                Prefs.grid = !Prefs.grid;
                break;
            case Qt.Key_M:
                Prefs.mirror = !Prefs.mirror;
                break;
            case Qt.Key_Escape:
                if (Cam.countdown > 0)
                    Cam.cancelCountdown();
                else
                    Cam.quit();
                break;
            default:
                event.accepted = false;
            }
        }

        DWindowHeader {
            id: header
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            controls: windowControls
            title: window.title
            onCloseRequested: Cam.quit()
        }

        Item {
            id: area
            anchors.top: header.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: root.gap
            anchors.rightMargin: root.rail ? root.railWidth : root.gap
            anchors.bottomMargin: root.rail ? root.gap : root.barHeight

            Stage {
                id: stage
                anchors.centerIn: parent
                width: Math.min(parent.width, parent.height * root.aspect)
                height: width / root.aspect
            }
        }

        // Controls. The same items are placed along the bottom or down the right side.
        Item {
            id: controls
            readonly property bool rail: root.rail

            x: rail ? area.x + area.width : 0
            y: rail ? area.y : area.y + area.height
            width: rail ? root.railWidth : root.width
            height: rail ? area.height : root.barHeight

            ModeSwitch {
                vertical: controls.rail
                x: (controls.width - width) / 2
                y: controls.rail ? Math.max(0, controls.height / 2 - 40 - height - Style.spacingXL) : Style.spacingM
            }

            ShutterButton {
                id: shutter
                x: (controls.width - width) / 2
                y: controls.rail ? (controls.height - height) / 2 : controls.height - height - Style.spacingM
            }

            Thumbnail {
                id: thumbnail
                x: controls.rail ? (controls.width - width) / 2 : shutter.x - width - 44
                y: controls.rail ? Math.min(controls.height - height, shutter.y + shutter.height + Style.spacingXL) : shutter.y + 12
            }

            DActionButton {
                visible: Cam.cameras.length > 1
                enabled: !Cam.session.recording && Cam.countdown === 0
                x: controls.rail ? (controls.width - width) / 2 : shutter.x + shutter.width + 44
                y: controls.rail ? 0 : shutter.y + 16
                buttonSize: 48
                iconSize: 24
                iconName: "cameraswitch"
                backgroundColor: Style.surfaceContainerHigh
                focusPolicy: Qt.TabFocus
                tooltipText: "Switch camera"
                onClicked: Cam.nextCamera()
            }
        }

        // The new photo, shrinking from the preview into the thumbnail.
        ClippingRectangle {
            id: flyer

            property string path: ""
            property real progress: 0
            property point from
            property point to
            property size start

            function launch(newPath: string) {
                if (Style.reduceMotion) {
                    thumbnail.show(newPath, "file://" + newPath, false);
                    return;
                }
                flight.stop();
                path = newPath;
                photo.source = "file://" + newPath;
            }

            function takeOff() {
                from = stage.mapToItem(root, 0, 0);
                to = thumbnail.mapToItem(root, 0, 0);
                start = Qt.size(stage.width, stage.height);
                flight.restart();
            }

            visible: flight.running
            x: from.x + (to.x - from.x) * progress
            y: from.y + (to.y - from.y) * progress
            width: start.width + (thumbnail.width - start.width) * progress
            height: start.height + (thumbnail.height - start.height) * progress
            radius: 28 + (thumbnail.radius - 28) * progress
            color: "transparent"

            Image {
                id: photo
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                sourceSize.height: 480
                asynchronous: true
                onStatusChanged: {
                    if (status === Image.Ready)
                        flyer.takeOff();
                    else if (status === Image.Error)
                        thumbnail.show(flyer.path, "", false);
                }
            }

            SequentialAnimation {
                id: flight

                NumberAnimation {
                    target: flyer
                    property: "progress"
                    from: 0
                    to: 1
                    duration: 480
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Style.expressiveCurves.emphasized
                }
                ScriptAction {
                    script: {
                        thumbnail.show(flyer.path, "file://" + flyer.path, false);
                        photo.source = "";
                    }
                }
            }
        }

        // Screen flash: a white window lights the face before the photo.
        Rectangle {
            anchors.fill: parent
            color: "white"
            opacity: Cam.flashing ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                Fade {}
            }
        }

        Connections {
            target: Cam.session
            property string videoPath: ""
            property var still: null

            function onPhotoSaved(path: string) {
                flyer.launch(path);
            }
            function onRecordingChanged() {
                if (!Cam.session.finishing)
                    return;
                still = null;
                videoPath = "";
                stage.grab(result => {
                    still = result;
                    showVideo();
                });
            }
            function onRecordingSaved(path: string) {
                videoPath = path;
                showVideo();
            }
            // The picture and the finished file arrive in either order.
            function showVideo() {
                if (videoPath)
                    thumbnail.show(videoPath, still ? still.url : "", true);
            }
        }
    }
}
