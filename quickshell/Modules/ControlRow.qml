pragma ComponentBehavior: Bound

import QtQuick
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Services

// One image control: a slider, a switch or a menu, whichever fits it.
Item {
    id: root

    required property var control
    readonly property int value: Look.values[control.key] ?? control.default
    readonly property bool usable: !Look.inactive[control.key]
    // The exposure menu has Manual (1) and one or more automatic modes, so it works as a switch.
    readonly property bool isExposureMode: control.key === "auto_exposure" && control.options.some(o => o.value === 1) && control.options.length > 1
    readonly property int automaticMode: control.default !== 1 ? control.default : control.options.find(o => o.value !== 1)?.value ?? 1
    // The driver's switch lets the frame rate drop. Ours keeps it steady.
    readonly property bool isSteady: control.key === "exposure_dynamic_framerate"

    width: parent?.width ?? 0
    implicitHeight: body.item?.implicitHeight || body.item?.height || 0
    height: implicitHeight

    Loader {
        id: body
        width: parent.width
        sourceComponent: root.control.type === "bool" || root.isExposureMode ? toggle : root.control.type === "menu" ? menu : slider
    }

    Component {
        id: toggle

        DToggle {
            text: root.control.label
            description: root.isSteady ? "Darker picture in dim light" : ""
            enabled: root.usable
            checked: root.isExposureMode ? root.value !== 1 : root.isSteady ? root.value === 0 : root.value === 1
            onToggled: on => Look.set(root.control.key, root.isExposureMode ? (on ? root.automaticMode : 1) : (on !== root.isSteady ? 1 : 0))
        }
    }

    Component {
        id: menu

        DDropdown {
            text: root.control.label
            enabled: root.usable
            dropdownWidth: 130
            addHorizontalPadding: true
            options: root.control.options.map(o => o.label === "Disabled" ? "Off" : o.label)
            optionValues: root.control.options.map(o => String(o.value))
            currentValue: String(root.value)
            onValueChanged: value => Look.set(root.control.key, parseInt(value))
        }
    }

    Component {
        id: slider

        Item {
            implicitHeight: 60

            StyledText {
                id: label
                anchors.left: parent.left
                anchors.right: number.left
                anchors.leftMargin: Style.spacingM
                height: 24
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                text: root.control.label
                font.weight: Style.fontWeightMedium
                color: root.usable ? Style.surfaceText : Style.onSurface_38
            }

            StyledText {
                id: number
                anchors.right: parent.right
                anchors.rightMargin: Style.spacingM
                height: 24
                verticalAlignment: Text.AlignVCenter
                text: root.usable ? root.value : "Auto"
                font.features: ({
                        "tnum": 1
                    })
                color: root.usable ? Style.surfaceVariantText : Style.onSurface_38
            }

            DSlider {
                id: control
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: label.bottom
                anchors.leftMargin: Style.spacingM
                anchors.rightMargin: Style.spacingM
                enabled: root.usable
                size: "xs"
                minimum: root.control.min
                maximum: root.control.max
                step: root.control.step
                showValue: false
                Accessible.name: root.control.label
                onSliderValueChanged: value => Look.set(root.control.key, value)

                // The slider changes its own value while it is dragged. Take the camera's answer afterwards.
                Binding on value {
                    value: root.value
                    when: !control.isDragging
                    restoreMode: Binding.RestoreNone
                }
            }
        }
    }
}
