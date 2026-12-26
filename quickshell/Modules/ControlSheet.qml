pragma ComponentBehavior: Bound

import QtQuick
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Services

// Image controls and settings. Slides in from the left in wide windows and up from the bottom in tall ones.
Rectangle {
    id: root

    property bool open: false
    property int page: 0
    // Lets a little of the picture through where it lies over it.
    property bool solid: false

    signal closeRequested

    radius: Style.cornerRadiusXL
    color: Style.withAlpha(Style.surfaceContainer, solid ? 1 : 0.95)
    clip: true

    // Keeps presses off the title bar area and the picture below.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onWheel: wheel => wheel.accepted = true
    }

    DButtonGroup {
        id: tabs
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: Style.spacingM
        size: "small"
        checkEnabled: false
        model: ["Image", "Settings"]
        currentIndex: root.page
        onSelectionChanged: (index, selected) => {
            if (selected)
                root.page = index;
        }
    }

    DActionButton {
        anchors.right: parent.right
        anchors.rightMargin: Style.spacingS
        anchors.verticalCenter: tabs.verticalCenter
        buttonSize: 40
        iconName: "close"
        focusPolicy: Qt.TabFocus
        tooltipText: "Close (S)"
        onClicked: root.closeRequested()
    }

    DFlickable {
        anchors.top: tabs.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: Style.spacingS
        anchors.bottomMargin: Style.spacingS
        // The fade is drawn as a rectangle, which would square off the rounded corners.
        fadeEdges: false
        contentWidth: width
        contentHeight: pages.implicitHeight + 2 * Style.spacingM
        clip: true

        Loader {
            id: pages
            x: Style.spacingM
            y: Style.spacingS
            width: parent.width - 2 * Style.spacingM
            sourceComponent: root.page === 0 ? image : settings
        }
    }

    Component {
        id: image
        ImagePage {}
    }

    Component {
        id: settings
        SettingsPage {}
    }
}
