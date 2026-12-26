#pragma once

#include <atomic>

#include <QElapsedTimer>
#include <QMutex>
#include <QObject>
#include <QPointer>
#include <QThreadPool>
#include <QTimer>
#include <QUrl>
#include <QVideoFrame>
#include <QVideoSink>
#include <QtQml/qqmlregistration.h>

#include <gst/app/gstappsink.h>
#include <gst/app/gstappsrc.h>
#include <gst/gst.h>

// Webcam preview and recording. One pipeline captures and feeds a QVideoSink. Recording is a second
// pipeline fed with the same frames, so starting or stopping it never disturbs the preview.
class CameraSession : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString device MEMBER m_device NOTIFY deviceChanged)
    Q_PROPERTY(int frameWidth MEMBER m_width NOTIFY formatChanged)
    Q_PROPERTY(int frameHeight MEMBER m_height NOTIFY formatChanged)
    Q_PROPERTY(int frameRate MEMBER m_frameRate NOTIFY formatChanged)
    Q_PROPERTY(bool mjpeg MEMBER m_mjpeg NOTIFY formatChanged)
    Q_PROPERTY(QVideoSink* videoSink READ videoSink WRITE setVideoSink NOTIFY videoSinkChanged)
    Q_PROPERTY(bool active READ active NOTIFY activeChanged)
    // GStreamer lists its plugins the first time a user runs anything that needs it, which can take 15 seconds.
    // start() may be called before that is done and takes effect afterwards.
    Q_PROPERTY(bool ready READ ready NOTIFY readyChanged)
    // Why there is no picture: "", "missing", "busy", "denied", "lost" or "failed". Cleared by the first frame.
    Q_PROPERTY(QString problem READ problem NOTIFY problemChanged)
    Q_PROPERTY(bool recording READ recording NOTIFY recordingChanged)
    Q_PROPERTY(bool finishing READ finishing NOTIFY recordingChanged)
    Q_PROPERTY(qint64 recordingMs READ recordingMs NOTIFY recordingMsChanged)
    Q_PROPERTY(QString encoder READ encoder NOTIFY recordingChanged)
    Q_PROPERTY(int framesShown READ framesShown)
    Q_PROPERTY(int framesDropped READ framesDropped)

public:
    explicit CameraSession(QObject* parent = nullptr);
    ~CameraSession() override;

    QVideoSink* videoSink() const { return m_sink; }
    void setVideoSink(QVideoSink* sink);
    bool ready() const { return m_clock; }
    bool active() const { return m_active; }
    QString problem() const { return m_problem; }
    bool recording() const { return m_starting || (m_record && !m_finishing); }
    bool finishing() const { return m_finishing; }
    qint64 recordingMs() const { return m_recordingMs; }
    QString encoder() const { return m_encoder; }
    int framesShown() const { return m_framesShown; }
    int framesDropped() const { return m_framesDropped; }

    Q_INVOKABLE bool start();
    Q_INVOKABLE void stop();
    // mic is a PulseAudio source name. Empty means the system default.
    Q_INVOKABLE bool startRecording(const QString& path, bool withSound = true, const QString& mic = {});
    Q_INVOKABLE void stopRecording();
    // Saves the next frame as a JPEG. Works while recording.
    Q_INVOKABLE bool takePhoto(const QString& path);

signals:
    void deviceChanged();
    void formatChanged();
    void videoSinkChanged();
    void readyChanged();
    void activeChanged();
    void problemChanged();
    void recordingChanged();
    void recordingMsChanged();
    void recordingSaved(const QString& path);
    void photoSaved(const QString& path);
    // "photo", "record", "disk" (too little space), "diskStop" (recording ended early for that) or "camera", plus the technical detail.
    void failed(const QString& what, const QString& detail);

private:
    static GstFlowReturn onSample(GstAppSink* sink, gpointer self);
    void handleSample(GstSample* sample);
    void deliverFrame();
    void pollBuses();
    void becomeReady();
    void setActive(bool active);
    void setProblem(const QString& problem);
    QString classify(const GError* error) const;
    bool diskLow(const QString& path) const;
    void savePhoto(GstSample* sample, const QString& path);
    void closeCapture();
    void recordingReady(GstElement* pipeline, GstClockTime base, const QString& error);
    void closeRecording(bool ok, const QString& detail = {});
    void finishRecordingBlocking();

    QString m_device = QStringLiteral("/dev/video0");
    int m_width = 1280;
    int m_height = 720;
    int m_frameRate = 30;
    bool m_mjpeg = true;
    QString m_problem;
    QPointer<QVideoSink> m_sink;

    // Null until GStreamer is ready.
    GstClock* m_clock = nullptr;
    bool m_startWhenReady = false;
    GstElement* m_capture = nullptr;
    GstElement* m_record = nullptr;
    QString m_recordPath;
    QString m_encoder;
    bool m_active = false;
    bool m_finishing = false;
    bool m_starting = false;
    bool m_stopWhenStarted = false;
    qint64 m_recordingMs = 0;
    int m_framesShown = 0;
    std::atomic<int> m_framesDropped = 0;
    QTimer m_poll;
    QElapsedTimer m_finishClock;
    QElapsedTimer m_diskClock;
    QThreadPool m_photoPool;
    QThreadPool m_startPool;

    // Shared with the GStreamer streaming thread.
    QMutex m_mutex;
    QVideoFrame m_pending;
    bool m_deliveryQueued = false;
    GstCaps* m_frameCaps = nullptr;
    QString m_photoPath;
    GstAppSrc* m_recordVideo = nullptr;
    GstClockTime m_captureBase = 0;
    GstClockTime m_recordBase = 0;
};
