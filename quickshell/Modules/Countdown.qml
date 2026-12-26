pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Services

// Seconds left on the timer, in the place of the tools, so the middle of the picture stays free for framing.
// The ring empties over the whole wait. A new number slides in from below while the old one leaves upwards.
Item {
    id: root

    readonly property int value: Cam.countdown
    // The two labels take turns: one shows the number, the other the one before it.
    property bool second: false
    property string firstText: ""
    property string secondText: ""
    property real remaining: 1
    property int total: 0

    width: 72
    height: 72
    opacity: value > 0 ? 1 : 0
    visible: opacity > 0

    onValueChanged: {
        if (value <= 0) {
            drain.stop();
            total = 0;
            return;
        }
        if (total === 0) {
            total = value;
            firstText = "";
            secondText = "";
            remaining = 1;
            if (!Style.reduceMotion)
                drain.restart();
        }
        if (Style.reduceMotion)
            remaining = value / total;
        if (second)
            firstText = value;
        else
            secondText = value;
        second = !second;
    }

    Behavior on opacity {
        Fade {}
    }

    NumberAnimation {
        id: drain
        target: root
        property: "remaining"
        from: 1
        to: 0
        duration: root.total * 1000
    }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Style.withAlpha(Style.surfaceContainer, 0.6)
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: Style.primary
            strokeWidth: 4
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: root.width / 2
                centerY: root.height / 2
                radiusX: root.width / 2 - 4
                radiusY: radiusX
                startAngle: -90
                sweepAngle: 360 * root.remaining
            }
        }
    }

    component Digit: StyledText {
        id: digit

        property bool current: false
        property real shift: 0

        anchors.centerIn: parent
        anchors.verticalCenterOffset: shift
        font.pixelSize: 32
        font.weight: Font.DemiBold
        color: Style.surfaceText
        opacity: current ? 1 : 0

        onCurrentChanged: {
            if (Style.reduceMotion)
                return;
            slide.from = current ? 10 : 0;
            slide.to = current ? 0 : -10;
            slide.restart();
        }

        Behavior on opacity {
            Fade {}
        }

        NumberAnimation {
            id: slide
            target: digit
            property: "shift"
            duration: 250
            easing.type: Easing.OutCubic
        }
    }

    Digit {
        text: root.firstText
        current: !root.second
    }

    Digit {
        text: root.secondText
        current: root.second
    }
}
