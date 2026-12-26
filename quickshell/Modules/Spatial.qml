import QtQuick
import qs.DCommon.Common

// Movement and size changes: Material's expressive curve, which overshoots slightly and settles.
NumberAnimation {
    property bool fast: false

    duration: Style.reduceMotion ? 0 : fast ? Style.expressiveDurations.expressiveFastSpatial : Style.expressiveDurations.expressiveDefaultSpatial
    easing.type: Easing.BezierSpline
    easing.bezierCurve: fast ? Style.expressiveCurves.expressiveFastSpatial : Style.expressiveCurves.expressiveDefaultSpatial
}
