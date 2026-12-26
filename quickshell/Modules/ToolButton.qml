import QtQuick
import qs.DCommon.Common
import qs.DCommon.Widgets

// Round on/off button for the pill over the preview. Shows label instead of the icon when there is one.
StyledButton {
    id: root

    property string iconName
    property string label: ""
    property bool on: false
    property string tip
    readonly property color ink: on ? Style.onSecondaryContainer : Style.surfaceText

    implicitWidth: 40
    implicitHeight: 40
    // A circle, so the outer buttons follow the round ends of the pill. Pressing squares it off a little.
    radius: pressed ? 14 : 20
    color: on ? Style.secondaryContainer : "transparent"
    focusPolicy: Qt.TabFocus

    Accessible.role: Accessible.CheckBox
    Accessible.name: tip
    Accessible.checked: on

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

    DIcon {
        anchors.centerIn: parent
        visible: !root.label
        name: root.iconName
        size: 20
        filled: root.on
        color: root.ink
    }

    StyledText {
        anchors.centerIn: parent
        visible: root.label
        text: root.label
        font.weight: Font.DemiBold
        color: root.ink
    }

    StateLayer {
        control: root
        stateColor: root.ink
        tooltipText: root.tip
    }

    FocusRing {
        visible: root.visualFocus
        radius: root.radius
    }
}
