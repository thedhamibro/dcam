#include "camerasession.h"

#include <thread>

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QImageWriter>
#include <QSaveFile>
#include <QStorageInfo>
#include <QVideoFrameFormat>

#include <gst/video/video.h>

#include <cstring>
#include <unistd.h>

namespace {

constexpr auto rawCaps = "video/x-raw,format=NV12,colorimetry=bt709";
constexpr int finishTimeoutMs = 10000;
constexpr int diskCheckMs = 1000;
constexpr qint64 minFreeBytes = 100 * 1000 * 1000;

// DCAM_TEST_SOURCE=1 swaps the webcam and mic for generated video and audio.
bool testSource() { return qEnvironmentVariable("DCAM_TEST_SOURCE") == QLatin1String("1"); }

bool hasElement(const char* name) {
    GstElementFactory* factory = gst_element_factory_find(name);
    if (!factory)
        return false;
    gst_object_unref(factory);
    return true;
}

QByteArray pickEncoder(QString* name) {
    struct Option {
        const char* element;
        const char* launch;
    };
    static constexpr Option options[] = {
        {"vah264enc", "vah264enc bitrate=6000"},
        {"vah264lpenc", "vah264lpenc bitrate=6000"},
        {"x264enc", "x264enc bitrate=6000 speed-preset=veryfast"},
        // Takes I420 only, and the camera frames are NV12.
        {"openh264enc", "videoconvert ! openh264enc bitrate=6000000"},
    };
    for (const Option& option : options) {
        if (hasElement(option.element)) {
            *name = QString::fromLatin1(option.element);
            return option.launch;
        }
    }
    return {};
}

QString takeError(GstMessage* message) {
    GError* error = nullptr;
    gst_message_parse_error(message, &error, nullptr);
    const QString text = QString::fromUtf8(error->message);
    g_error_free(error);
    return text;
}

QImage toImage(GstSample* sample) {
    GstVideoInfo from;
    if (!gst_video_info_from_caps(&from, gst_sample_get_caps(sample)))
        return {};
    GstVideoInfo to;
    gst_video_info_set_format(&to, GST_VIDEO_FORMAT_RGBx, from.width, from.height);
    // The converter refuses to work between different frame rates.
    to.fps_n = from.fps_n;
    to.fps_d = from.fps_d;
    GstVideoConverter* converter = gst_video_converter_new(&from, &to, nullptr);
    if (!converter)
        return {};
    GstVideoFrame in;
    if (!gst_video_frame_map(&in, &from, gst_sample_get_buffer(sample), GST_MAP_READ)) {
        gst_video_converter_free(converter);
        return {};
    }
    GstBuffer* buffer = gst_buffer_new_allocate(nullptr, GST_VIDEO_INFO_SIZE(&to), nullptr);
    GstVideoFrame out;
    gst_video_frame_map(&out, &to, buffer, GST_MAP_READWRITE);
    gst_video_converter_frame(converter, &in, &out);
    gst_video_converter_free(converter);
    const QImage image = QImage(static_cast<const uchar*>(GST_VIDEO_FRAME_PLANE_DATA(&out, 0)), from.width, from.height,
        GST_VIDEO_FRAME_PLANE_STRIDE(&out, 0), QImage::Format_RGBX8888).convertToFormat(QImage::Format_RGB888);
    gst_video_frame_unmap(&out);
    gst_buffer_unref(buffer);
    gst_video_frame_unmap(&in);
    return image;
}

GstElement* parse(const QByteArray& launch, QString* error) {
    GError* failure = nullptr;
    GstElement* pipeline = gst_parse_launch(launch.constData(), &failure);
    if (failure) {
        *error = QString::fromUtf8(failure->message);
        g_error_free(failure);
        if (pipeline)
            gst_object_unref(pipeline);
        return nullptr;
    }
    return pipeline;
}

void setString(GstElement* pipeline, const char* element, const char* property, const QString& value) {
    GstElement* target = gst_bin_get_by_name(GST_BIN(pipeline), element);
    if (!target)
        return;
    g_object_set(target, property, QFile::encodeName(value).constData(), nullptr);
    gst_object_unref(target);
}

} // namespace

CameraSession::CameraSession(QObject* parent) : QObject(parent) {
    m_poll.setInterval(50);
    connect(&m_poll, &QTimer::timeout, this, &CameraSession::pollBuses);

    // Detached, so closing the window does not wait for it. The guard is only read back on this thread.
    std::thread([guard = QPointer(this)] {
        gst_init(nullptr, nullptr);
        if (auto* app = QCoreApplication::instance())
            QMetaObject::invokeMethod(app, [guard] {
                if (guard)
                    guard->becomeReady();
            }, Qt::QueuedConnection);
    }).detach();
}

void CameraSession::becomeReady() {
    m_clock = gst_system_clock_obtain();
    emit readyChanged();
    if (std::exchange(m_startWhenReady, false))
        start();
}

CameraSession::~CameraSession() {
    finishRecordingBlocking();
    closeCapture();
    m_photoPool.waitForDone();
    gst_clear_caps(&m_frameCaps);
    gst_clear_object(&m_clock);
}

void CameraSession::setVideoSink(QVideoSink* sink) {
    if (m_sink == sink)
        return;
    m_sink = sink;
    emit videoSinkChanged();
}

void CameraSession::setActive(bool active) {
    if (m_active == active)
        return;
    m_active = active;
    emit activeChanged();
}

void CameraSession::setProblem(const QString& problem) {
    if (m_problem == problem)
        return;
    m_problem = problem;
    emit problemChanged();
}

// Asks the device node first, since GStreamer reports a missing and a forbidden camera much the same way.
QString CameraSession::classify(const GError* error) const {
    const QByteArray node = QFile::encodeName(m_device);
    if (::access(node.constData(), F_OK) != 0)
        return m_active ? QStringLiteral("lost") : QStringLiteral("missing");
    if (::access(node.constData(), R_OK | W_OK) != 0)
        return QStringLiteral("denied");
    if (m_active)
        return QStringLiteral("lost");
    if (error && error->domain == GST_RESOURCE_ERROR && error->code == GST_RESOURCE_ERROR_BUSY)
        return QStringLiteral("busy");
    return QStringLiteral("failed");
}

bool CameraSession::diskLow(const QString& path) const {
    const QStorageInfo storage(QFileInfo(path).absolutePath());
    return storage.isValid() && storage.bytesAvailable() < minFreeBytes;
}

bool CameraSession::start() {
    if (m_capture)
        return true;
    if (!m_clock) {
        m_startWhenReady = true;
        return true;
    }
    if (!testSource() && !QFile::exists(m_device)) {
        if (m_problem != QLatin1String("lost"))
            setProblem(QStringLiteral("missing"));
        return false;
    }

    const QByteArray size = QByteArray(",width=") + QByteArray::number(m_width) + ",height=" + QByteArray::number(m_height)
        + ",framerate=" + (testSource() ? QByteArray() : QByteArray("[1/1,")) + QByteArray::number(m_frameRate)
        + (testSource() ? "/1" : "/1]");
    // By default frames can arrive as DMA buffers. VA-API can fail to read them, and in the Flatpak reading one
    // on the CPU has crashed the app with SIGBUS.
    const QByteArray source = testSource()
        ? "videotestsrc is-live=true pattern=smpte ! video/x-raw" + size
        : m_mjpeg ? "v4l2src name=cam io-mode=mmap ! image/jpeg" + size + " ! jpegdec"
                  : "v4l2src name=cam io-mode=mmap ! video/x-raw" + size;
    QString error;
    m_capture = parse(source + " ! videoconvert ! " + rawCaps + " ! appsink name=out max-buffers=2 drop=true sync=false", &error);
    if (!m_capture) {
        setProblem(QStringLiteral("failed"));
        emit failed(QStringLiteral("camera"), error);
        return false;
    }
    setString(m_capture, "cam", "device", m_device);

    GstElement* out = gst_bin_get_by_name(GST_BIN(m_capture), "out");
    GstAppSinkCallbacks callbacks = {};
    callbacks.new_sample = &CameraSession::onSample;
    gst_app_sink_set_callbacks(GST_APP_SINK(out), &callbacks, this, nullptr);
    gst_object_unref(out);

    // Both pipelines run on one clock with known base times, so frame times carry over to the recording.
    gst_pipeline_use_clock(GST_PIPELINE(m_capture), m_clock);
    gst_element_set_start_time(m_capture, GST_CLOCK_TIME_NONE);
    m_captureBase = gst_clock_get_time(m_clock);
    gst_element_set_base_time(m_capture, m_captureBase);
    m_poll.start();
    // A failure here also posts an error message, which pollBuses reports.
    gst_element_set_state(m_capture, GST_STATE_PLAYING);
    return true;
}

void CameraSession::stop() {
    m_startWhenReady = false;
    stopRecording();
    closeCapture();
}

void CameraSession::closeCapture() {
    if (!m_capture)
        return;
    gst_element_set_state(m_capture, GST_STATE_NULL);
    gst_object_unref(m_capture);
    m_capture = nullptr;
    if (!m_record)
        m_poll.stop();
    {
        QMutexLocker lock(&m_mutex);
        m_photoPath.clear();
        m_pending = {};
    }
    setActive(false);
}

GstFlowReturn CameraSession::onSample(GstAppSink* sink, gpointer self) {
    if (GstSample* sample = gst_app_sink_pull_sample(sink)) {
        static_cast<CameraSession*>(self)->handleSample(sample);
        gst_sample_unref(sample);
    }
    return GST_FLOW_OK;
}

void CameraSession::handleSample(GstSample* sample) {
    GstBuffer* buffer = gst_sample_get_buffer(sample);
    GstVideoInfo info;
    if (!buffer || !gst_video_info_from_caps(&info, gst_sample_get_caps(sample)))
        return;

    QVideoFrameFormat format(QSize(info.width, info.height), QVideoFrameFormat::Format_NV12);
    format.setColorSpace(QVideoFrameFormat::ColorSpace_BT709);
    format.setColorRange(QVideoFrameFormat::ColorRange_Video);
    QVideoFrame frame(format);
    GstVideoFrame source;
    if (gst_video_frame_map(&source, &info, buffer, GST_MAP_READ)) {
        if (frame.map(QVideoFrame::WriteOnly)) {
            for (int plane = 0; plane < 2; ++plane) {
                const int rows = plane == 0 ? info.height : (info.height + 1) / 2;
                const int from = GST_VIDEO_FRAME_PLANE_STRIDE(&source, plane);
                const int to = frame.bytesPerLine(plane);
                const auto* in = static_cast<const uchar*>(GST_VIDEO_FRAME_PLANE_DATA(&source, plane));
                uchar* dest = frame.bits(plane);
                for (int row = 0; row < rows; ++row)
                    std::memcpy(dest + row * to, in + row * from, qMin(from, to));
            }
            frame.unmap();
        }
        gst_video_frame_unmap(&source);
    }

    QMutexLocker lock(&m_mutex);
    gst_caps_replace(&m_frameCaps, gst_sample_get_caps(sample));
    if (!m_photoPath.isEmpty())
        savePhoto(sample, std::exchange(m_photoPath, {}));
    if (m_recordVideo && GST_BUFFER_PTS_IS_VALID(buffer)) {
        const GstClockTime taken = m_captureBase + GST_BUFFER_PTS(buffer);
        if (taken >= m_recordBase) {
            GstBuffer* copy = gst_buffer_copy(buffer);
            GST_BUFFER_PTS(copy) = taken - m_recordBase;
            GST_BUFFER_DTS(copy) = GST_CLOCK_TIME_NONE;
            gst_app_src_push_buffer(m_recordVideo, copy);
        }
    }
    if (m_deliveryQueued)
        ++m_framesDropped;
    m_pending = frame;
    if (!m_deliveryQueued) {
        m_deliveryQueued = true;
        QMetaObject::invokeMethod(this, &CameraSession::deliverFrame, Qt::QueuedConnection);
    }
}

void CameraSession::deliverFrame() {
    QVideoFrame frame;
    {
        QMutexLocker lock(&m_mutex);
        frame = std::exchange(m_pending, {});
        m_deliveryQueued = false;
    }
    if (!m_capture)
        return;
    setProblem({});
    setActive(true);
    ++m_framesShown;
    if (m_sink)
        m_sink->setVideoFrame(frame);
}

bool CameraSession::takePhoto(const QString& path) {
    if (!m_active)
        return false;
    QDir().mkpath(QFileInfo(path).absolutePath());
    QMutexLocker lock(&m_mutex);
    if (!m_photoPath.isEmpty())
        return false;
    m_photoPath = path;
    return true;
}

void CameraSession::savePhoto(GstSample* sample, const QString& path) {
    gst_sample_ref(sample);
    m_photoPool.start([this, sample, path] {
        const QImage image = toImage(sample);
        gst_sample_unref(sample);
        // QSaveFile only puts the photo in place once it is fully written.
        QSaveFile file(path);
        QString error;
        if (image.isNull()) {
            error = QStringLiteral("the frame could not be converted");
        } else if (!file.open(QIODevice::WriteOnly)) {
            error = file.errorString();
        } else {
            QImageWriter writer(&file, "jpg");
            writer.setQuality(95);
            if (!writer.write(image))
                error = writer.errorString();
            else if (!file.commit())
                error = file.errorString();
        }
        QMetaObject::invokeMethod(this, [this, path, error] {
            if (error.isEmpty())
                emit photoSaved(path);
            else
                emit failed(diskLow(path) ? QStringLiteral("disk") : QStringLiteral("photo"), error);
        }, Qt::QueuedConnection);
    });
}

bool CameraSession::startRecording(const QString& path, bool withSound, const QString& micName) {
    if (!m_active || m_record || m_starting)
        return false;

    const QByteArray encoder = pickEncoder(&m_encoder);
    if (encoder.isEmpty()) {
        emit failed(QStringLiteral("record"), QStringLiteral("no H.264 encoder found"));
        return false;
    }
    QDir().mkpath(QFileInfo(path).absolutePath());
    if (diskLow(path)) {
        emit failed(QStringLiteral("disk"), path);
        return false;
    }

    const QByteArray mic = testSource() ? "audiotestsrc name=mic is-live=true volume=0.1" : "pulsesrc name=mic";
    const QByteArray sound = withSound
        ? mic + " ! audioconvert ! audioresample ! audio/x-raw,rate=48000,channels=2 ! avenc_aac ! aacparse ! queue ! mux."
        : QByteArray();
    // Fragments keep the file playable if the app dies mid-recording. A normal stop turns it into a plain MP4.
    const QByteArray launch = "appsrc name=video is-live=true format=time max-buffers=60 max-bytes=0 leaky-type=downstream ! queue ! " + encoder
        + " ! h264parse ! queue ! mux. " + sound
        + " mp4mux name=mux fragment-duration=1000 fragment-mode=first-moov-then-finalise ! filesink name=file";
    GstCaps* caps = nullptr;
    {
        QMutexLocker lock(&m_mutex);
        caps = gst_caps_ref(m_frameCaps);
    }
    m_recordPath = path;
    m_starting = true;
    m_stopWhenStarted = false;
    m_recordingMs = 0;
    emit recordingMsChanged();
    emit recordingChanged();

    // Loading the encoder takes a quarter of a second, long enough to freeze the preview and the shutter.
    m_startPool.start([this, launch, path, caps, micName] {
        QString error;
        GstElement* pipeline = parse(launch, &error);
        GstClockTime base = 0;
        if (pipeline) {
            setString(pipeline, "file", "location", path);
            if (!micName.isEmpty() && !testSource())
                setString(pipeline, "mic", "device", micName);
            GstElement* video = gst_bin_get_by_name(GST_BIN(pipeline), "video");
            gst_app_src_set_caps(GST_APP_SRC(video), caps);
            gst_object_unref(video);
            gst_pipeline_use_clock(GST_PIPELINE(pipeline), m_clock);
            gst_element_set_start_time(pipeline, GST_CLOCK_TIME_NONE);
            gst_element_set_state(pipeline, GST_STATE_READY);
            base = gst_clock_get_time(m_clock);
            gst_element_set_base_time(pipeline, base);
            // A failure here also posts an error message, which pollBuses reports.
            gst_element_set_state(pipeline, GST_STATE_PLAYING);
        }
        gst_caps_unref(caps);
        QMetaObject::invokeMethod(this, [this, pipeline, base, error] { recordingReady(pipeline, base, error); }, Qt::QueuedConnection);
    });
    return true;
}

void CameraSession::recordingReady(GstElement* pipeline, GstClockTime base, const QString& error) {
    m_starting = false;
    m_record = pipeline;
    if (!pipeline) {
        emit recordingChanged();
        emit failed(QStringLiteral("record"), error);
        return;
    }
    {
        QMutexLocker lock(&m_mutex);
        m_recordBase = base;
        m_recordVideo = GST_APP_SRC(gst_bin_get_by_name(GST_BIN(pipeline), "video"));
    }
    m_diskClock.start();
    m_poll.start();
    emit recordingChanged();
    if (m_stopWhenStarted)
        stopRecording();
}

void CameraSession::stopRecording() {
    if (m_starting) {
        m_stopWhenStarted = true;
        return;
    }
    if (!m_record || m_finishing)
        return;
    GstAppSrc* video = nullptr;
    {
        QMutexLocker lock(&m_mutex);
        video = std::exchange(m_recordVideo, nullptr);
    }
    if (video) {
        gst_app_src_end_of_stream(video);
        gst_object_unref(video);
    }
    if (GstElement* mic = gst_bin_get_by_name(GST_BIN(m_record), "mic")) {
        gst_element_send_event(mic, gst_event_new_eos());
        gst_object_unref(mic);
    }
    m_finishing = true;
    m_finishClock.start();
    emit recordingChanged();
}

void CameraSession::closeRecording(bool ok, const QString& detail) {
    GstAppSrc* video = nullptr;
    {
        QMutexLocker lock(&m_mutex);
        video = std::exchange(m_recordVideo, nullptr);
    }
    if (video)
        gst_object_unref(video);
    gst_element_set_state(m_record, GST_STATE_NULL);
    gst_object_unref(m_record);
    m_record = nullptr;
    m_finishing = false;
    if (!m_capture)
        m_poll.stop();
    emit recordingChanged();
    if (ok)
        emit recordingSaved(m_recordPath);
    else
        emit failed(diskLow(m_recordPath) ? QStringLiteral("disk") : QStringLiteral("record"), detail);
}

// Quitting mid-recording still has to write the end of the file, or it will not play.
void CameraSession::finishRecordingBlocking() {
    if (m_starting) {
        m_startPool.waitForDone();
        QCoreApplication::sendPostedEvents(this, QEvent::MetaCall);
    }
    if (!m_record)
        return;
    stopRecording();
    GstBus* bus = gst_element_get_bus(m_record);
    GstMessage* message = gst_bus_timed_pop_filtered(bus, 3 * GST_SECOND, static_cast<GstMessageType>(GST_MESSAGE_EOS | GST_MESSAGE_ERROR));
    if (message)
        gst_message_unref(message);
    gst_object_unref(bus);
    gst_element_set_state(m_record, GST_STATE_NULL);
    gst_object_unref(m_record);
    m_record = nullptr;
}

void CameraSession::pollBuses() {
    if (m_capture) {
        GstBus* bus = gst_element_get_bus(m_capture);
        GstMessage* message = gst_bus_pop_filtered(bus, static_cast<GstMessageType>(GST_MESSAGE_EOS | GST_MESSAGE_ERROR));
        gst_object_unref(bus);
        if (message) {
            GError* error = nullptr;
            if (GST_MESSAGE_TYPE(message) == GST_MESSAGE_ERROR)
                gst_message_parse_error(message, &error, nullptr);
            const QString problem = classify(error);
            const QString detail = error ? QString::fromUtf8(error->message) : QStringLiteral("end of stream");
            g_clear_error(&error);
            gst_message_unref(message);
            stopRecording();
            closeCapture();
            const bool news = m_problem != problem;
            setProblem(problem);
            if (news)
                emit failed(QStringLiteral("camera"), detail);
        }
    }
    if (!m_record)
        return;
    GstBus* bus = gst_element_get_bus(m_record);
    GstMessage* message = gst_bus_pop_filtered(bus, static_cast<GstMessageType>(GST_MESSAGE_EOS | GST_MESSAGE_ERROR));
    gst_object_unref(bus);
    if (message) {
        const bool ok = GST_MESSAGE_TYPE(message) == GST_MESSAGE_EOS;
        const QString error = ok ? QString() : takeError(message);
        gst_message_unref(message);
        closeRecording(ok, error);
        return;
    }
    if (m_finishing) {
        if (m_finishClock.elapsed() > finishTimeoutMs)
            closeRecording(false, QStringLiteral("timed out while finishing the file"));
        return;
    }
    if (m_diskClock.elapsed() > diskCheckMs) {
        m_diskClock.start();
        if (diskLow(m_recordPath)) {
            stopRecording();
            emit failed(QStringLiteral("diskStop"), m_recordPath);
            return;
        }
    }
    m_recordingMs = (gst_clock_get_time(m_clock) - m_recordBase) / GST_MSECOND;
    emit recordingMsChanged();
}
