import QtQuick
import qs.DCommon.Common

// Opacity changes. Short enough to keep with reduced motion on.
NumberAnimation {
    duration: Style.expressiveDurations.expressiveEffects
    easing.type: Easing.OutCubic
}
