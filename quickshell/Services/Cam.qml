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
    readonly property string problem: session.problem
    // Short message about the last action, cleared after a few seconds.
    property string notice: ""
    property bool noticeIsError: false
    property bool quitting: false

    // QVideoFrameFormat::Format_Jpeg, which QML has no name for.
    readonly property int jpegFormat: 29

    // Largest format up to 1080p that runs smoothly. MJPEG wins ties, USB webcams need it for high resolutions.
    readonly property var format: {
        let best = null;
        for (const f of devices.defaultVideoInput.videoFormats) {
            const width = f.resolution.width;
            const height = f.resolution.height;
            if (width > 1920 || height > 1080)
                continue;
            const mjpeg = f.pixelFormat === jpegFormat;
            const score = (f.maxFrameRate >= 24 ? 1e9 : 0) + width * height * 10 + (mjpeg ? 1 : 0);
            if (!best || score > best.score)
                best = {
                    "score": score,
                    "width": width,
                    "height": height,
                    "rate": Math.max(1, Math.ceil(f.maxFrameRate)),
                    "mjpeg": mjpeg
                };
        }
        return best ?? {
            "width": 1280,
            "height": 720,
            "rate": 30,
            "mjpeg": true
        };
    }

    function folder(variable: string, fallback: string): string {
        return Quickshell.env(variable) || Quickshell.env("HOME") + fallback;
    }

    function stamp(): string {
        return Qt.formatDateTime(new Date(), "yyyyMMdd_HHmmss_zzz");
    }

    function say(message: string, isError: bool) {
        notice = message;
        noticeIsError = isError;
        noticeTimer.restart();
    }

    function takePhoto() {
        if (!session.takePhoto(folder("DCAM_PHOTO_DIR", "/Pictures/Camera") + "/photo_" + stamp() + ".jpg"))
            console.warn("cannot take a photo: camera active", session.active);
    }

    function startRecording() {
        const sound = devices.audioInputs.length > 0;
        if (!session.startRecording(folder("DCAM_VIDEO_DIR", "/Videos/Camera") + "/video_" + stamp() + ".mp4", sound))
            console.warn("cannot record: camera active", session.active, "recording", session.recording);
        else if (!sound)
            say("No microphone found, recording without sound", false);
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
        session.start();
    }

    Timer {
        id: noticeTimer
        interval: 4000
        onTriggered: root.notice = ""
    }

    // Picks the camera up again once it is plugged in, freed or allowed.
    Timer {
        interval: 2000
        repeat: true
        running: session.problem !== "" && !root.quitting
        onTriggered: session.start()
    }

    MediaDevices {
        id: devices
    }

    CameraSession {
        id: session
        device: Quickshell.env("DCAM_DEVICE") || devices.defaultVideoInput.id.toString() || "/dev/video0"
        frameWidth: root.format.width
        frameHeight: root.format.height
        frameRate: root.format.rate
        mjpeg: root.format.mjpeg
        onActiveChanged: console.info("camera active", active)
        onProblemChanged: console.info("camera problem", problem || "none")
        onRecordingChanged: {
            if (root.quitting && !recording && !finishing)
                Backend.quit();
        }
        onFailed: (what, detail) => {
            console.warn("failed:", what, detail);
            if (what === "diskStop")
                root.say("Disk almost full. Recording stopped and saved", true);
            else if (what === "disk")
                root.say("Not enough disk space", true);
            else if (what === "photo")
                root.say("Could not save the photo", true);
            else if (what === "record")
                root.say("Recording failed", true);
        }
        onPhotoSaved: path => {
            console.info("saved", path);
            root.say("Photo saved", false);
        }
        onRecordingSaved: path => {
            console.info("saved", path);
            // Leaves the reason a recording ended early on screen.
            if (!(root.notice && root.noticeIsError))
                root.say("Video saved", false);
        }
    }

    Component.onCompleted: Backend.subscribe("camera", data => {
        switch (data.action) {
        case "photo.take":
            root.takePhoto();
            break;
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
