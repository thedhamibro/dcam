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

        StyledText {
            anchors.centerIn: parent
            width: parent.width - 2 * Style.spacingL
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            visible: !Cam.session.active
            text: Cam.error || "Starting camera"
            color: Style.surfaceVariantText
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
