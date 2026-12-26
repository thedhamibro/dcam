#include "camerasession.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QVideoFrameFormat>

#include <gst/video/video.h>

#include <cstring>

namespace {

constexpr auto rawCaps = "video/x-raw,format=NV12,colorimetry=bt709";
constexpr int finishTimeoutMs = 10000;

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
        {"openh264enc", "openh264enc bitrate=6000000"},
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
    gst_init(nullptr, nullptr);
    m_clock = gst_system_clock_obtain();
    m_poll.setInterval(50);
    connect(&m_poll, &QTimer::timeout, this, &CameraSession::pollBuses);
}

CameraSession::~CameraSession() {
    finishRecordingBlocking();
    closeCapture();
    gst_object_unref(m_clock);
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

bool CameraSession::start() {
    if (m_capture)
        return true;

    const QByteArray size = QByteArray(",width=") + QByteArray::number(m_width) + ",height=" + QByteArray::number(m_height)
        + ",framerate=" + QByteArray::number(m_frameRate) + "/1";
    const QByteArray source = testSource()
        ? "videotestsrc is-live=true pattern=ball ! video/x-raw" + size
        : "v4l2src name=cam ! image/jpeg" + size + " ! jpegdec";
    QString error;
    m_capture = parse(source + " ! videoconvert ! " + rawCaps + " ! appsink name=out max-buffers=2 drop=true sync=false", &error);
    if (!m_capture) {
        emit errorOccurred(error);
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
    setActive(true);
    ++m_framesShown;
    if (m_sink)
        m_sink->setVideoFrame(frame);
}

bool CameraSession::startRecording(const QString& path) {
    if (!m_active || m_record)
        return false;

    const QByteArray encoder = pickEncoder(&m_encoder);
    if (encoder.isEmpty()) {
        emit errorOccurred(tr("No H.264 encoder found"));
        return false;
    }
    QDir().mkpath(QFileInfo(path).absolutePath());

    const QByteArray mic = testSource() ? "audiotestsrc name=mic is-live=true volume=0.1" : "pulsesrc name=mic";
    QString error;
    m_record = parse("appsrc name=video is-live=true format=time max-buffers=60 max-bytes=0 leaky-type=downstream ! queue ! " + encoder
            + " ! h264parse ! queue ! mux. " + mic
            + " ! audioconvert ! audioresample ! audio/x-raw,rate=48000,channels=2 ! avenc_aac ! aacparse ! queue ! mux."
              // Fragments keep the file playable if the app dies mid-recording. A normal stop turns it into a plain MP4.
              " mp4mux name=mux fragment-duration=1000 fragment-mode=first-moov-then-finalise ! filesink name=file",
        &error);
    if (!m_record) {
        emit errorOccurred(error);
        return false;
    }
    setString(m_record, "file", "location", path);
    m_recordPath = path;

    auto* video = GST_APP_SRC(gst_bin_get_by_name(GST_BIN(m_record), "video"));
    GstCaps* caps = gst_caps_from_string(rawCaps);
    gst_caps_set_simple(caps, "width", G_TYPE_INT, m_width, "height", G_TYPE_INT, m_height, "framerate", GST_TYPE_FRACTION, m_frameRate, 1, nullptr);
    gst_app_src_set_caps(video, caps);
    gst_caps_unref(caps);

    gst_pipeline_use_clock(GST_PIPELINE(m_record), m_clock);
    gst_element_set_start_time(m_record, GST_CLOCK_TIME_NONE);
    const GstClockTime base = gst_clock_get_time(m_clock);
    gst_element_set_base_time(m_record, base);
    gst_element_set_state(m_record, GST_STATE_PLAYING);
    {
        QMutexLocker lock(&m_mutex);
        m_recordBase = base;
        m_recordVideo = video;
    }
    m_recordingMs = 0;
    emit recordingMsChanged();
    emit recordingChanged();
    return true;
}

void CameraSession::stopRecording() {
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

void CameraSession::closeRecording(bool ok, const QString& error) {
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
        emit errorOccurred(error);
}

// Quitting mid-recording still has to write the end of the file, or it will not play.
void CameraSession::finishRecordingBlocking() {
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
            const QString error = GST_MESSAGE_TYPE(message) == GST_MESSAGE_ERROR ? takeError(message) : tr("The camera stopped");
            gst_message_unref(message);
            stopRecording();
            closeCapture();
            emit errorOccurred(error);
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
            closeRecording(false, tr("The recording could not be finished"));
        return;
    }
    m_recordingMs = (gst_clock_get_time(m_clock) - m_recordBase) / GST_MSECOND;
    emit recordingMsChanged();
}
