pragma Singleton

import QtQuick
import Quickshell

// What the user picked. Kept for this run only until phase 4 saves it.
Singleton {
    property string mode: "photo"
    property int timer: 0
    property bool flash: false
    property bool grid: false
    property bool mirror: true
    property bool reduceMotion: Quickshell.env("DCAM_REDUCE_MOTION") === "1"

    readonly property bool video: mode === "video"
    readonly property var timerSteps: [0, 3, 5, 10]

    function nextTimer() {
        timer = timerSteps[(timerSteps.indexOf(timer) + 1) % timerSteps.length];
    }

    function toggleMode() {
        mode = video ? "photo" : "video";
    }
}
