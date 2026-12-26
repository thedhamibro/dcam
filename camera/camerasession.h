#pragma once

#include <atomic>

#include <QElapsedTimer>
#include <QMutex>
#include <QObject>
#include <QPointer>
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
    Q_PROPERTY(QVideoSink* videoSink READ videoSink WRITE setVideoSink NOTIFY videoSinkChanged)
    Q_PROPERTY(bool active READ active NOTIFY activeChanged)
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
    bool active() const { return m_active; }
    bool recording() const { return m_record && !m_finishing; }
    bool finishing() const { return m_finishing; }
    qint64 recordingMs() const { return m_recordingMs; }
    QString encoder() const { return m_encoder; }
    int framesShown() const { return m_framesShown; }
    int framesDropped() const { return m_framesDropped; }

    Q_INVOKABLE bool start();
    Q_INVOKABLE void stop();
    Q_INVOKABLE bool startRecording(const QString& path);
    Q_INVOKABLE void stopRecording();

signals:
    void deviceChanged();
    void formatChanged();
    void videoSinkChanged();
    void activeChanged();
    void recordingChanged();
    void recordingMsChanged();
    void recordingSaved(const QString& path);
    void errorOccurred(const QString& message);

private:
    static GstFlowReturn onSample(GstAppSink* sink, gpointer self);
    void handleSample(GstSample* sample);
    void deliverFrame();
    void pollBuses();
    void setActive(bool active);
    void closeCapture();
    void closeRecording(bool ok, const QString& error = {});
    void finishRecordingBlocking();

    QString m_device = QStringLiteral("/dev/video0");
    int m_width = 1280;
    int m_height = 720;
    int m_frameRate = 30;
    QPointer<QVideoSink> m_sink;

    GstClock* m_clock = nullptr;
    GstElement* m_capture = nullptr;
    GstElement* m_record = nullptr;
    QString m_recordPath;
    QString m_encoder;
    bool m_active = false;
    bool m_finishing = false;
    qint64 m_recordingMs = 0;
    int m_framesShown = 0;
    std::atomic<int> m_framesDropped = 0;
    QTimer m_poll;
    QElapsedTimer m_finishClock;

    // Shared with the GStreamer streaming thread.
    QMutex m_mutex;
    QVideoFrame m_pending;
    bool m_deliveryQueued = false;
    GstAppSrc* m_recordVideo = nullptr;
    GstClockTime m_captureBase = 0;
    GstClockTime m_recordBase = 0;
};
