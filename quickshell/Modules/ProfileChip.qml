import QtQuick
import qs.DCommon.Common
import qs.DCommon.Widgets

// A saved look. Press to apply. The cross asks once more before it deletes.
StyledButton {
    id: root

    property string name
    property bool current: false
    property bool asking: false
    readonly property color ink: asking ? Style.onErrorContainer : current ? Style.onSecondaryContainer : Style.surfaceText

    signal removed

    implicitWidth: Math.min(label.implicitWidth, 180) + 52
    implicitHeight: 36
    radius: pressed ? 10 : 18
    color: asking ? Style.errorContainer : current ? Style.secondaryContainer : "transparent"
    border.width: current || asking ? 0 : 1
    border.color: Style.outlineVariant
    focusPolicy: Qt.TabFocus

    Accessible.role: Accessible.Button
    Accessible.name: asking ? "Delete profile " + name : "Apply profile " + name

    Behavior on radius {
        Spatial {
            fast: true
        }
    }
    Behavior on color {
        DColorAnim {
            duration: Style.expressiveDurations.expressiveEffects
        }
    }

    Timer {
        running: root.asking
        interval: 3000
        onTriggered: root.asking = false
    }

    StyledText {
        id: label
        anchors.left: parent.left
        anchors.right: cross.left
        anchors.leftMargin: Style.spacingL
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: root.name
        font.weight: Font.Medium
        color: root.ink
    }

    StateLayer {
        control: root
        stateColor: root.ink
    }

    DActionButton {
        id: cross
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        buttonSize: 28
        iconSize: 16
        iconName: root.asking ? "delete" : "close"
        iconColor: root.ink
        focusPolicy: Qt.TabFocus
        tooltipText: root.asking ? "Press again to delete" : "Delete"
        onClicked: {
            if (root.asking)
                root.removed();
            else
                root.asking = true;
        }
    }

    FocusRing {
        visible: root.visualFocus
        radius: root.radius
    }
}
