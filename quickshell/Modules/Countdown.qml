import QtQuick
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Services

// Big seconds counter. Every number pops in and shrinks a little until the next one.
Item {
    id: root

    readonly property int value: Cam.countdown
    property int shown: 0

    opacity: value > 0 ? 1 : 0
    visible: opacity > 0
    onValueChanged: {
        if (value <= 0)
            return;
        shown = value;
        if (!Style.reduceMotion)
            pop.restart();
    }

    Behavior on opacity {
        Fade {}
    }

    DMaterialShape {
        anchors.centerIn: parent
        width: 168
        height: 168
        shape: "cookie9"
        color: Style.withAlpha(Style.primaryContainer, 0.92)
        rotation: -root.shown * 20

        Behavior on rotation {
            Spatial {}
        }
    }

    StyledText {
        id: number
        anchors.centerIn: parent
        text: root.shown
        font.pixelSize: 88
        font.weight: Font.DemiBold
        color: Style.onPrimaryContainer
    }

    SequentialAnimation {
        id: pop

        Spatial {
            target: number
            property: "scale"
            from: 0.4
            to: 1
        }
        NumberAnimation {
            target: number
            property: "scale"
            to: 0.88
            duration: 450
            easing.type: Easing.InQuad
        }
    }
}
