pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import QtMultimedia
import Dcam.Camera
import qs.Common

// The one camera session, plus the commands that `dcam ipc` forwards.
Singleton {
    id: root

    readonly property alias session: session
    readonly property string problem: session.problem
    // Short message about the last action, cleared after a few seconds.
    property string notice: ""
    property bool noticeIsError: false
    property bool quitting: false
    // Seconds left before the shutter fires, 0 when no timer is running.
    property int countdown: 0
    // The window is white to light the face.
    property bool flashing: false

    readonly property var cameras: devices.videoInputs
    property string chosenId: ""
    // Device paths change between boots, so a saved choice is found again by name.
    readonly property string forcedId: Quickshell.env("DCAM_DEVICE") || ""
    readonly property var camera: cameras.find(c => c.id.toString() === (forcedId || chosenId)) ?? cameras.find(c => c.description === Prefs.camera) ?? devices.defaultVideoInput

    readonly property var mics: devices.audioInputs
    // A chosen microphone that is unplugged falls back to the default one.
    readonly property string micId: mics.some(m => m.id.toString() === Prefs.mic) ? Prefs.mic : ""
    readonly property bool wantsSound: Prefs.mic !== "none"

    // Camera, resolution and microphone can only change while nothing is running.
    readonly property bool idle: !session.recording && !session.finishing && countdown === 0 && !flashing

    // A photo was just captured, before it is saved.
    signal photoTaken

    // QVideoFrameFormat::Format_Jpeg, which QML has no name for.
    readonly property int jpegFormat: 29

    // Every size the camera has, largest first, with its best frame rate.
    readonly property var resolutions: {
        const rates = {};
        for (const f of camera.videoFormats) {
            const key = f.resolution.width + "x" + f.resolution.height;
            rates[key] = Math.max(rates[key] ?? 0, Math.round(f.maxFrameRate));
        }
        const area = key => key.split("x").reduce((a, b) => a * b, 1);
        return Object.keys(rates).sort((a, b) => area(b) - area(a)).map(key => ({
                    "key": key,
                    "rate": rates[key]
                }));
    }
    // "1280x720", or "" to pick automatically.
    readonly property string resolution: {
        const wanted = Prefs.forCamera(camera.description).resolution ?? "";
        return resolutions.some(r => r.key === wanted) ? wanted : "";
    }

    // Largest format up to 1080p that runs smoothly. MJPEG wins ties, USB webcams need it for high resolutions.
    readonly property var format: {
        let best = null;
        for (const f of camera.videoFormats) {
            const width = f.resolution.width;
            const height = f.resolution.height;
            if (resolution ? resolution !== width + "x" + height : width > 1920 || height > 1080)
                continue;
            const mjpeg = f.pixelFormat === jpegFormat;
            const score = (f.maxFrameRate >= 24 ? 1e9 : 0) + width * height * 10 + Math.min(f.maxFrameRate, 60) / 10 + (mjpeg ? 0.05 : 0);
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
        else
            photoTaken();
    }

    // The big button: stop, cancel, or start with the timer and flash the user picked.
    function shutter() {
        if (countdown > 0)
            cancelCountdown();
        else if (session.recording)
            session.stopRecording();
        else if (!session.active || session.finishing || flashing)
            return;
        else if (Prefs.timer > 0)
            countdown = Prefs.timer;
        else
            fire();
    }

    function cancelCountdown() {
        countdown = 0;
    }

    function fire() {
        if (Prefs.video)
            startRecording();
        else if (Prefs.flash)
            flashing = true;
        else
            takePhoto();
    }

    function nextCamera() {
        const at = cameras.findIndex(c => c.id === camera.id);
        useCamera(cameras[(at + 1) % cameras.length].id.toString());
    }

    function useCamera(id: string) {
        if (!idle || id === camera.id.toString())
            return;
        session.stop();
        chosenId = id;
        Prefs.camera = camera.description;
        session.start();
    }

    function useResolution(key: string) {
        if (!idle || key === resolution)
            return;
        session.stop();
        Prefs.setForCamera(camera.description, "resolution", key);
        session.start();
    }

    function startRecording() {
        const sound = wantsSound && mics.length > 0;
        if (!session.startRecording(folder("DCAM_VIDEO_DIR", "/Videos/Camera") + "/video_" + stamp() + ".mp4", sound, micId))
            console.warn("cannot record: camera active", session.active, "recording", session.recording);
        else if (wantsSound && !sound)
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
        Prefs.save();
        if (session.recording)
            session.stopRecording();
        if (!session.finishing)
            Backend.quit();
    }

    function open() {
        if (Prefs.broken)
            say("The settings file is damaged. Changes will not be saved", true);
        session.start();
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.countdown > 0
        onTriggered: {
            root.countdown--;
            if (root.countdown === 0)
                root.fire();
        }
    }

    // Gives the webcam time to adjust to the white screen.
    Timer {
        interval: 600
        running: root.flashing
        onTriggered: {
            root.flashing = false;
            root.takePhoto();
        }
    }

    // Leaves a trace in the log when the UI froze, for example while the computer was out of memory.
    Timer {
        property real last: 0

        interval: 500
        repeat: true
        running: session.active
        onRunningChanged: last = 0
        onTriggered: {
            const now = Date.now();
            if (last && now - last > 1500)
                console.warn("the UI froze for", now - last - interval, "ms");
            last = now;
        }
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
        device: root.forcedId || root.camera.id.toString() || "/dev/video0"
        frameWidth: root.format.width
        frameHeight: root.format.height
        frameRate: root.format.rate
        mjpeg: root.format.mjpeg
        onActiveChanged: {
            console.info("camera active", active);
            if (!active)
                root.cancelCountdown();
            // Generated video has no image controls, unless a test names a device for them.
            if (active && (Quickshell.env("DCAM_TEST_SOURCE") !== "1" || Quickshell.env("DCAM_DEVICE")))
                Look.load(device);
            else
                Look.clear();
        }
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
        }
        onRecordingSaved: path => {
            console.info("saved", path);
            console.info("frames shown", session.framesShown, "dropped", session.framesDropped);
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
        case "shutter":
            root.shutter();
            break;
        case "mode.toggle":
            if (!session.recording && root.countdown === 0)
                Prefs.toggleMode();
            break;
        case "profile.apply":
            if (Look.applyProfile(data.name))
                root.say(data.name, false);
            else
                root.say("No profile called " + data.name, true);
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
