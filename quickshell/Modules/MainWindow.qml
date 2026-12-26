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
    implicitHeight: 540
    minimumSize: Qt.size(400, 440)
    color: Style.surface

    onClosed: Cam.quit()
    Component.onCompleted: Cam.open()

    FocusScope {
        id: root
        anchors.fill: parent
        focus: true

        // Controls sit at the side of wide windows and at the bottom of tall ones, floating over the picture.
        readonly property bool rail: width > height * 1.2
        readonly property real edge: Style.spacingL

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

        Stage {
            id: stage
            anchors.fill: parent
            bottomReserve: root.rail ? 0 : root.height - modes.y + Style.spacingM
        }

        // The top of the picture moves the window, like a title bar.
        MouseArea {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 72
            enabled: Host.ownWindowDecorations
            onPressed: windowControls.tryStartMove()
            onDoubleClicked: windowControls.tryToggleMaximize()
        }

        StagePill {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Style.spacingM
        }

        WindowPill {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: Style.spacingM
            anchors.rightMargin: Style.spacingM
            controls: windowControls
            onCloseRequested: Cam.quit()
        }

        ModeSwitch {
            id: modes
            vertical: root.rail
            x: Math.round(shutter.x + (shutter.width - width) / 2)
            y: Math.round(shutter.y - height - (root.rail ? Style.spacingXL : Style.spacingM))
        }

        ShutterButton {
            id: shutter
            size: 76
            x: Math.round(root.rail ? root.width - width - root.edge : (root.width - width) / 2)
            y: Math.round(root.rail ? (root.height - height) / 2 : root.height - height - root.edge)
        }

        Thumbnail {
            id: thumbnail
            x: Math.round(root.rail ? shutter.x + (shutter.width - width) / 2 : shutter.x - width - 44)
            y: Math.round(root.rail ? shutter.y + shutter.height + Style.spacingXL : shutter.y + (shutter.height - height) / 2)
        }

        DActionButton {
            visible: Cam.cameras.length > 1
            enabled: !Cam.session.recording && Cam.countdown === 0
            x: Math.round(root.rail ? shutter.x + (shutter.width - width) / 2 : shutter.x + shutter.width + 48)
            y: Math.round(root.rail ? modes.y - height - Style.spacingL : shutter.y + (shutter.height - height) / 2)
            buttonSize: 48
            iconSize: 24
            iconName: "cameraswitch"
            backgroundColor: Style.withAlpha(Style.surfaceContainer, 0.88)
            focusPolicy: Qt.TabFocus
            tooltipText: "Switch camera"
            onClicked: Cam.nextCamera()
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
                from = stage.picture.mapToItem(root, 0, 0);
                to = thumbnail.mapToItem(root, 0, 0);
                start = Qt.size(stage.picture.width, stage.picture.height);
                flight.restart();
            }

            visible: flight.running
            x: from.x + (to.x - from.x) * progress
            y: from.y + (to.y - from.y) * progress
            width: start.width + (thumbnail.width - start.width) * progress
            height: start.height + (thumbnail.height - start.height) * progress
            radius: thumbnail.radius * progress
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

    // Last, so the window edges can be dragged on top of the picture.
    FloatingWindowControls {
        id: windowControls
        targetWindow: window
    }
}
