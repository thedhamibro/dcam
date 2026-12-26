import QtQuick
import QtMultimedia
import Quickshell

ShellRoot {
    id: root
    readonly property string out: Quickshell.env("DCAM_OUT")
    property int frames: 0
    property int lastFrames: 0
    property string phase: "start"
    function mark(m) { console.warn("SPIKE", Date.now(), m); }

    MediaDevices { id: devices }

    CaptureSession {
        videoOutput: preview
        camera: Camera {
            id: cam
            cameraDevice: devices.defaultVideoInput
            onErrorOccurred: (e, s) => root.mark("camera error " + e + " " + s)
            onActiveChanged: root.mark("camera active " + active)
            Component.onCompleted: {
                const f = cameraDevice.videoFormats.filter(x => x.resolution.width === 1280)[0];
                if (f) cameraFormat = f;
                start();
            }
        }
        audioInput: AudioInput { id: mic }
        imageCapture: ImageCapture {
            id: still
            quality: ImageCapture.VeryHighQuality
            onImageSaved: (id, path) => root.mark("photo saved " + path)
            onErrorOccurred: (id, e, s) => root.mark("photo error " + e + " " + s)
        }
        recorder: MediaRecorder {
            id: rec
            quality: MediaRecorder.HighQuality
            outputLocation: "file://" + root.out + "/video.mp4"
            mediaFormat { fileFormat: MediaFormat.MPEG4; videoCodec: MediaFormat.VideoCodec.H264; audioCodec: MediaFormat.AudioCodec.AAC }
            onRecorderStateChanged: {
                root.mark("recorder state " + recorderState + " duration " + duration);
                if (root.phase === "stopping" && recorderState === MediaRecorder.StoppedState) quit.start();
            }
            onErrorOccurred: (e, s) => root.mark("recorder error " + e + " " + s)
        }
    }

    Connections {
        target: preview.videoSink
        function onVideoFrameChanged() { root.frames++; }
    }

    FloatingWindow {
        title: "dcam spike"
        implicitWidth: 960
        implicitHeight: 600
        color: "#141218"
        VideoOutput { id: preview; anchors.fill: parent; anchors.margins: 16 }
    }

    // One-second frame counter, tagged with the current phase.
    Timer {
        interval: 1000; running: true; repeat: true
        onTriggered: { root.mark("fps " + (root.frames - root.lastFrames) + " " + root.phase); root.lastFrames = root.frames; }
    }

    Timer { interval: 2000; running: true; onTriggered: {
        root.phase = "preview"; root.mark("mic " + mic.device.description); preview.grabToImage(r => root.mark("preview grab " + r.saveToFile(root.out + "/preview.png"))); } }
    Timer { interval: 5000; running: true; onTriggered: still.captureToFile(root.out + "/photo.jpg") }
    Timer { interval: 6500; running: true; onTriggered: { root.phase = "record"; rec.record(); } }
    Timer { interval: 36700; running: true; onTriggered: { root.phase = "stopping"; rec.stop(); } }
    Timer { interval: 45000; running: true; onTriggered: { root.mark("hard timeout"); Qt.quit(); } }
    Timer { id: quit; interval: 1000; onTriggered: { cam.stop(); Qt.quit(); } }
}
