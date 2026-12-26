pragma ComponentBehavior: Bound

import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Widgets
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Services

FloatingWindow {
    id: window

    title: "Camera"
    implicitWidth: 960
    implicitHeight: 640
    minimumSize: Qt.size(400, 360)
    color: Style.surface

    onClosed: Cam.quit()
    Component.onCompleted: {
        Cam.session.videoSink = preview.videoSink;
        Cam.open();
    }

    FloatingWindowControls {
        id: windowControls
        targetWindow: window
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

    ClippingRectangle {
        id: stage
        anchors.top: header.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: bar.top
        anchors.margins: Style.spacingL
        anchors.topMargin: 0
        radius: 28
        color: Style.surfaceContainer

        VideoOutput {
            id: preview
            anchors.fill: parent
            fillMode: VideoOutput.PreserveAspectCrop
            opacity: Cam.session.active ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: 300
                    easing.type: Easing.OutCubic
                }
            }
        }

        CameraProblem {
            anchors.centerIn: parent
            width: Math.min(420, parent.width - 2 * Style.spacingL)
            visible: !Cam.session.active
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Style.spacingL
            width: Math.min(noticeText.implicitWidth + 2 * Style.spacingL, parent.width - 2 * Style.spacingL)
            height: 40
            radius: 20
            color: Cam.noticeIsError ? Style.errorContainer : Style.inverseSurface
            opacity: Cam.notice ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: 200
                }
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

    Item {
        id: bar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 72

        // Plain controls for now. Phase 3 replaces this bar.
        Row {
            anchors.centerIn: parent
            spacing: Style.spacingM

            DButton {
                text: "Photo"
                iconName: "photo_camera"
                enabled: Cam.session.active
                onClicked: Cam.takePhoto()
            }

            DButton {
                variant: "tonal"
                text: Cam.session.recording ? "Stop" : Cam.session.finishing ? "Saving" : "Record"
                iconName: Cam.session.recording ? "stop" : "videocam"
                enabled: Cam.session.active && !Cam.session.finishing
                onClicked: Cam.toggleRecording()
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                visible: Cam.session.recording
                text: {
                    const seconds = Math.floor(Cam.session.recordingMs / 1000);
                    return Math.floor(seconds / 60) + ":" + String(seconds % 60).padStart(2, "0");
                }
                color: Style.surfaceText
            }
        }
    }
}
