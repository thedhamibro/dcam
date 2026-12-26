pragma ComponentBehavior: Bound

import QtQuick
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Services

// Fills the preview area while there is no picture, and says what to do about it.
Column {
    id: root

    // Drops the icon when there is little height.
    property bool compact: false
    readonly property var info: ({
            "missing": ["videocam_off", "No camera found", "Plug in a webcam. It will start by itself."],
            "lost": ["videocam_off", "Camera disconnected", "Plug it back in to continue."],
            "busy": ["videocam_off", "Camera in use", "Another app is using it. Close that app or its call, and this will start by itself."],
            "denied": ["lock", "No access to the camera", "Your user is not allowed to open it. On most systems, adding your user to the video group and logging in again fixes this."],
            "failed": ["error", "The camera did not start", "Unplug it and plug it back in, or try another app to check that it works."]
        })
    readonly property var current: info[Cam.problem] ?? null

    spacing: compact ? Style.spacingS : Style.spacingM

    DIcon {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: root.current !== null && !root.compact
        name: root.current?.[0] ?? "videocam_off"
        size: 48
        color: Style.surfaceVariantText
    }

    StyledText {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: root.current?.[1] ?? "Starting camera"
        font.pixelSize: Style.fontSizeLarge
        font.weight: Font.Medium
        color: Style.surfaceText
    }

    StyledText {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        visible: root.current !== null
        text: root.current?.[2] ?? ""
        color: Style.surfaceVariantText
    }

    DButton {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: root.current !== null
        variant: "tonal"
        iconName: "refresh"
        text: "Try again"
        onClicked: Cam.open()
    }
}
