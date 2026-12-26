pragma ComponentBehavior: Bound

import QtQuick
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Services

// Profiles and the camera's own image controls.
Column {
    id: root

    property bool naming: false

    spacing: Style.spacingM

    function save() {
        const name = field.text.trim();
        if (!name) {
            field.shake();
            return;
        }
        Look.saveProfile(name);
        stopNaming();
    }

    function stopNaming() {
        naming = false;
        field.text = "";
    }

    StyledText {
        width: parent.width
        visible: Look.items.length === 0
        topPadding: Style.spacingL
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: Cam.session.active ? "This camera has no image controls" : "No camera"
        color: Style.surfaceVariantText
    }

    SectionTitle {
        visible: Look.items.length > 0
        text: "Profiles"
    }

    Flow {
        width: parent.width
        visible: Look.items.length > 0
        spacing: Style.spacingS

        Repeater {
            model: Look.profiles

            ProfileChip {
                required property var modelData
                name: modelData.name
                current: Look.matches(modelData)
                onClicked: Look.applyProfile(name)
                onRemoved: Look.removeProfile(name)
            }
        }

        DButton {
            visible: !root.naming
            buttonHeight: 36
            variant: "tonal"
            iconName: "add"
            text: "Save this look"
            onClicked: {
                root.naming = true;
                field.forceActiveFocus();
            }
        }
    }

    Row {
        width: parent.width
        visible: root.naming
        spacing: Style.spacingS

        DTextField {
            id: field
            width: parent.width - saveButton.width - cancelButton.width - 2 * parent.spacing
            placeholderText: "Name, for example Evening"
            maximumLength: 40
            onAccepted: root.save()
        }

        DActionButton {
            id: saveButton
            anchors.verticalCenter: parent.verticalCenter
            buttonSize: 40
            iconName: "check"
            iconColor: Style.primary
            focusPolicy: Qt.TabFocus
            tooltipText: "Save"
            onClicked: root.save()
        }

        DActionButton {
            id: cancelButton
            anchors.verticalCenter: parent.verticalCenter
            buttonSize: 40
            iconName: "close"
            focusPolicy: Qt.TabFocus
            tooltipText: "Cancel"
            onClicked: root.stopNaming()
        }
    }

    Repeater {
        model: Look.sections

        Column {
            id: section

            required property var modelData

            width: root.width
            spacing: Style.spacingXS

            SectionTitle {
                text: section.modelData.title
            }

            Repeater {
                model: section.modelData.controls

                ControlRow {
                    required property var modelData
                    control: modelData
                }
            }
        }
    }

    DButton {
        visible: Look.items.length > 0
        enabled: Look.changed
        variant: "outlined"
        iconName: "restart_alt"
        text: "Reset image"
        onClicked: Look.reset()
    }

    StyledText {
        width: parent.width
        visible: Look.items.length > 0
        wrapMode: Text.WordWrap
        text: "These change the camera itself, so other apps see them too until it loses power."
        font.pixelSize: Style.fontSizeSmall
        color: Style.surfaceVariantText
    }
}
