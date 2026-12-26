pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import QtMultimedia
import Dcam.Camera

// The one camera session, plus the commands that `dcam ipc` forwards.
Singleton {
    id: root

    readonly property alias session: session
    property string error: ""
    property bool quitting: false

    function newVideoPath(): string {
        const dir = Quickshell.env("DCAM_VIDEO_DIR") || Quickshell.env("HOME") + "/Videos/Camera";
        return dir + "/video_" + Qt.formatDateTime(new Date(), "yyyyMMdd_HHmmss") + ".mp4";
    }

    function startRecording() {
        if (!session.startRecording(newVideoPath()))
            console.warn("cannot record: camera active", session.active, "recording", session.recording);
    }

    function toggleRecording() {
        if (session.recording)
            session.stopRecording();
        else
            startRecording();
    }

    // Saves a running recording before the app goes away.
    function quit() {
        quitting = true;
        if (session.recording)
            session.stopRecording();
        if (!session.finishing)
            Backend.quit();
    }

    function open() {
        error = "";
        session.start();
    }

    MediaDevices {
        id: devices
    }

    CameraSession {
        id: session
        device: devices.defaultVideoInput.id.toString() || "/dev/video0"
        onActiveChanged: console.info("camera active", active)
        onRecordingChanged: {
            if (root.quitting && !recording && !finishing)
                Backend.quit();
        }
        onErrorOccurred: message => {
            console.warn("camera:", message);
            root.error = message;
        }
        onRecordingSaved: path => console.info("saved", path)
    }

    Component.onCompleted: Backend.subscribe("camera", data => {
        switch (data.action) {
        case "record.start":
            root.startRecording();
            break;
        case "record.stop":
            session.stopRecording();
            break;
        case "record.toggle":
            root.toggleRecording();
            break;
        }
    })
}
