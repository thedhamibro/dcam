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
    implicitHeight: 560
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

        readonly property real aspect: Cam.format.width / Cam.format.height
        readonly property real contentHeight: height - header.height
        // Smallest gaps: around the picture, and around the controls.
        readonly property real gap: Style.spacingL
        readonly property real tight: Style.spacingM
        readonly property real shutterSize: 68

        // Controls go wherever they leave the bigger picture.
        readonly property real widthWithBar: Math.min(width - 2 * gap, (contentHeight - shutterSize - modes.barHeight - 2 * tight - Style.spacingS) * aspect)
        readonly property real widthWithRail: Math.min(width - gap - shutterSize - 2 * tight, (contentHeight - gap) * aspect)
        readonly property bool rail: widthWithRail > widthWithBar

        // Spare width is shared equally left of the picture, between it and the controls, and right of them.
        // In very wide windows the controls stay near the picture and the sides take the rest.
        readonly property real railGap: Math.min(56, (width - stage.width - shutterSize) / 3)
        readonly property real railMargin: (width - stage.width - railGap - shutterSize) / 2
        readonly property real railShutterY: stage.y + (stage.height - shutterSize) / 2
        // Spare height first loosens the controls, then goes equally above and below everything.
        readonly property real spare: Math.max(0, contentHeight - stage.height - shutterSize - modes.barHeight - 2 * tight - Style.spacingS)
        readonly property real grow: Math.min(12, spare * 0.1)
        readonly property real loosen: Math.min(Style.spacingXL, spare * 0.15)
        readonly property real barMargin: (spare - grow - 1.5 * loosen) / 2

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

        Stage {
            id: stage
            width: Math.floor(root.rail ? root.widthWithRail : root.widthWithBar)
            height: Math.floor(width / root.aspect)
            x: Math.round(root.rail ? root.railMargin : (root.width - width) / 2)
            y: Math.round(header.height + (root.rail ? Math.max(0, (root.contentHeight - root.gap - height) / 2) : root.barMargin))
        }

        // Controls. The same items are placed under the picture or to the right of it.
        ModeSwitch {
            id: modes
            readonly property real barHeight: cellHeightBar + 8

            vertical: root.rail
            x: Math.round(shutter.x + (shutter.width - width) / 2)
            y: Math.round(root.rail ? root.railShutterY - height - Style.spacingXL : stage.y + stage.height + root.tight + root.loosen)
        }

        ShutterButton {
            id: shutter
            size: root.shutterSize + (root.rail ? 0 : root.grow)
            x: Math.round(root.rail ? stage.x + stage.width + root.railGap : (root.width - width) / 2)
            y: Math.round(root.rail ? root.railShutterY : modes.y + modes.height + Style.spacingS + root.loosen / 2)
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
            backgroundColor: Style.surfaceContainerHigh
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
