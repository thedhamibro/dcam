import QtQuick
import qs.DCommon.Common
import qs.DCommon.Widgets

// Window buttons floating over the picture. Hidden when the desktop draws its own title bar.
Rectangle {
    id: root

    required property FloatingWindowControls controls
    signal closeRequested

    implicitWidth: buttons.implicitWidth + 8
    implicitHeight: 48
    radius: height / 2
    color: Style.withAlpha(Style.surfaceContainer, 0.88)
    visible: Host.ownWindowDecorations

    Row {
        id: buttons
        anchors.centerIn: parent
        spacing: Style.spacingXS

        ToolButton {
            visible: root.controls.canMinimize
            iconName: "minimize"
            tip: "Minimize"
            onClicked: root.controls.tryMinimize()
        }

        ToolButton {
            visible: root.controls.canMaximize
            iconName: root.controls.targetWindow.maximized ? "fullscreen_exit" : "fullscreen"
            tip: root.controls.targetWindow.maximized ? "Restore" : "Maximize"
            onClicked: root.controls.tryToggleMaximize()
        }

        ToolButton {
            iconName: "close"
            tip: "Close"
            onClicked: root.closeRequested()
        }
    }
}
