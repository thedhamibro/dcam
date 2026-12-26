pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// What the user picked, kept in ~/.config/dcam/settings.json. The mode is not kept: the app opens ready for a photo.
Singleton {
    id: root

    property string mode: "photo"
    property int timer: 0
    property bool flash: false
    property bool grid: false
    property bool mirror: true
    // "auto" fills the window when little gets hidden, "whole" always shows everything, "fill" always fills.
    property string fill: "auto"
    property bool lessMotion: false
    // Name of the camera, "" for the system default.
    property string camera: ""
    // Id of the microphone, "" for the system default, "none" for silent videos.
    property string mic: ""
    // By camera name: { resolution: "1280x720", values: {key: number}, profiles: [{name, values}] }
    property var cameras: ({})

    readonly property bool video: mode === "video"
    readonly property var timerSteps: [0, 3, 5, 10]
    // Read by the shared widgets.
    readonly property bool reduceMotion: lessMotion || Quickshell.env("DCAM_REDUCE_MOTION") === "1"

    readonly property var saved: ["timer", "flash", "grid", "mirror", "fill", "lessMotion", "camera", "mic", "cameras"]
    property bool ready: false
    // The file exists but cannot be read. It is left alone, so a typo does not cost the profiles in it.
    property bool broken: false

    function nextTimer() {
        timer = timerSteps[(timerSteps.indexOf(timer) + 1) % timerSteps.length];
    }

    function toggleMode() {
        mode = video ? "photo" : "video";
    }

    function forCamera(name: string): var {
        return cameras[name] ?? {};
    }

    function setForCamera(name: string, key: string, value: var) {
        if (!name)
            return;
        cameras = Object.assign({}, cameras, {
            [name]: Object.assign({}, cameras[name], {
                [key]: value
            })
        });
    }

    function load(text: string) {
        try {
            const data = JSON.parse(text);
            for (const key of saved)
                if (data[key] !== undefined && typeof data[key] === typeof root[key] && data[key] !== null)
                    root[key] = data[key];
            if (!timerSteps.includes(timer))
                timer = 0;
        } catch (e) {
            broken = true;
            console.warn("settings file is not valid JSON, changes will not be saved:", file.path);
        }
    }

    function changed() {
        if (ready)
            saveTimer.restart();
    }

    function save() {
        if (!saveTimer.running)
            return;
        saveTimer.stop();
        if (broken)
            return;
        const data = {};
        for (const key of saved)
            data[key] = root[key];
        file.setText(JSON.stringify(data, null, 2) + "\n");
    }

    onTimerChanged: changed()
    onFlashChanged: changed()
    onGridChanged: changed()
    onMirrorChanged: changed()
    onFillChanged: changed()
    onLessMotionChanged: changed()
    onCameraChanged: changed()
    onMicChanged: changed()
    onCamerasChanged: changed()

    // Read before anything else runs, so the first picture already comes from the right camera.
    Component.onCompleted: {
        const text = file.text();
        if (text)
            load(text);
        ready = true;
    }
    Component.onDestruction: save()

    // Slider moves arrive many times a second.
    Timer {
        id: saveTimer
        interval: 300
        onTriggered: {
            // save() only acts while a save is due.
            start();
            root.save();
        }
    }

    FileView {
        id: file
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/dcam/settings.json"
        blockLoading: true
        blockWrites: true
        atomicWrites: true
        printErrors: false
        onSaveFailed: error => console.warn("cannot save settings:", FileViewError.toString(error))
    }
}
