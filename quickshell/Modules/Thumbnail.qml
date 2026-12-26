pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Services

// The last photo or video. Opens it in the default app.
StyledButton {
    id: root

    property url picture
    property string path: ""
    property bool video: false

    function show(newPath: string, newPicture: url, isVideo: bool) {
        path = newPath;
        // Before picture, which decides its load size from it.
        video = isVideo;
        picture = newPicture;
        pop.restart();
    }

    implicitWidth: 56
    implicitHeight: 56
    radius: 16
    color: Style.withAlpha(Style.surfaceContainer, 0.88)
    enabled: path !== ""
    focusPolicy: Qt.TabFocus
    onClicked: Qt.openUrlExternally("file://" + path)

    Accessible.role: Accessible.Button
    Accessible.name: path ? "Open the last capture" : "No captures yet"

    DIcon {
        anchors.centerIn: parent
        visible: !root.path
        name: "photo_library"
        size: 24
        color: Style.onSurface_38
    }

    ClippingRectangle {
        anchors.fill: parent
        visible: root.path
        radius: root.radius
        color: "transparent"

        Image {
            anchors.fill: parent
            source: root.picture
            fillMode: Image.PreserveAspectCrop
            sourceSize: String(root.picture).startsWith("itemgrabber:") ? undefined : Qt.size(0, 112)
            asynchronous: true
        }
    }

    Rectangle {
        anchors.centerIn: parent
        visible: root.path && root.video
        width: 28
        height: 28
        radius: 14
        color: Style.withAlpha(Style.surfaceContainer, 0.88)

        DIcon {
            anchors.centerIn: parent
            name: "play_arrow"
            size: 18
            filled: true
            color: Style.surfaceText
        }
    }

    StateLayer {
        control: root
        disabled: !root.enabled
        tooltipText: root.path ? "Open" : null
    }

    FocusRing {
        visible: root.visualFocus
        radius: root.radius
    }

    SequentialAnimation {
        id: pop

        Spatial {
            target: root
            property: "scale"
            from: Style.reduceMotion ? 1 : 0.8
            to: 1
        }
    }
}
