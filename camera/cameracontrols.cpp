#include "cameracontrols.h"

#include <cerrno>
#include <cstring>

#include <fcntl.h>
#include <linux/videodev2.h>
#include <sys/ioctl.h>
#include <unistd.h>

#include <QDebug>
#include <QFile>

namespace {

int retryIoctl(int fd, unsigned long request, void* arg) {
    int result;
    do {
        result = ioctl(fd, request, arg);
    } while (result < 0 && errno == EINTR);
    return result;
}

// "White Balance, Automatic" -> "white_balance_automatic", the same keys v4l2-ctl uses.
QString keyFor(const QString& name) {
    QString key;
    for (const QChar c : name) {
        if (c.isLetterOrNumber())
            key += c.toLower();
        else if (!key.isEmpty() && !key.endsWith(u'_'))
            key += u'_';
    }
    while (key.endsWith(u'_'))
        key.chop(1);
    return key;
}

QVariantList menuOptions(int fd, const v4l2_query_ext_ctrl& control) {
    QVariantList options;
    for (qint64 i = control.minimum; i <= control.maximum; i++) {
        v4l2_querymenu item = {};
        item.id = control.id;
        item.index = quint32(i);
        // Menus may have holes.
        if (retryIoctl(fd, VIDIOC_QUERYMENU, &item) < 0)
            continue;
        const QString label = control.type == V4L2_CTRL_TYPE_INTEGER_MENU
            ? QString::number(item.value)
            : QString::fromUtf8(reinterpret_cast<const char*>(item.name));
        options << QVariantMap{{"value", int(i)}, {"label", label}};
    }
    return options;
}

} // namespace

CameraControls::CameraControls(QObject* parent) : QObject(parent) {
    m_pool.setMaxThreadCount(1);
}

CameraControls::~CameraControls() {
    m_pool.waitForDone();
}

CameraControls::State CameraControls::readState(int fd, const QMap<QString, Control>& controls) {
    State state;
    for (auto it = controls.begin(); it != controls.end(); ++it) {
        v4l2_control value = {it->id, 0};
        if (retryIoctl(fd, VIDIOC_G_CTRL, &value) == 0)
            state.values.insert(it.key(), value.value);
        v4l2_query_ext_ctrl info = {};
        info.id = it->id;
        if (retryIoctl(fd, VIDIOC_QUERY_EXT_CTRL, &info) == 0 && (info.flags & (V4L2_CTRL_FLAG_INACTIVE | V4L2_CTRL_FLAG_GRABBED)))
            state.inactive.insert(it.key(), true);
    }
    return state;
}

void CameraControls::clear() {
    m_generation++;
    m_device.clear();
    m_card.clear();
    m_items.clear();
    m_values.clear();
    m_inactive.clear();
    m_controls.clear();
    m_pending.clear();
    emit loaded();
    emit valuesChanged();
}

void CameraControls::load(const QString& device) {
    const int generation = ++m_generation;
    m_pending.clear();
    m_pool.start([this, device, generation] {
        QString card;
        QVariantList items;
        QMap<QString, Control> controls;
        State state;
        const int fd = open(QFile::encodeName(device).constData(), O_RDWR | O_NONBLOCK | O_CLOEXEC);
        if (fd >= 0) {
            v4l2_capability capability = {};
            if (retryIoctl(fd, VIDIOC_QUERYCAP, &capability) == 0)
                card = QString::fromUtf8(reinterpret_cast<const char*>(capability.card));

            v4l2_query_ext_ctrl control = {};
            control.id = V4L2_CTRL_FLAG_NEXT_CTRL;
            while (retryIoctl(fd, VIDIOC_QUERY_EXT_CTRL, &control) == 0) {
                const quint32 group = V4L2_CTRL_ID2WHICH(control.id);
                const bool isInt = control.type == V4L2_CTRL_TYPE_INTEGER;
                const bool isBool = control.type == V4L2_CTRL_TYPE_BOOLEAN;
                const bool isMenu = control.type == V4L2_CTRL_TYPE_MENU || control.type == V4L2_CTRL_TYPE_INTEGER_MENU;
                const bool usable = !(control.flags & (V4L2_CTRL_FLAG_DISABLED | V4L2_CTRL_FLAG_READ_ONLY | V4L2_CTRL_FLAG_WRITE_ONLY | V4L2_CTRL_FLAG_HAS_PAYLOAD));
                if (usable && (isInt || isBool || isMenu) && (group == V4L2_CTRL_CLASS_USER || group == V4L2_CTRL_CLASS_CAMERA)) {
                    const QString name = QString::fromUtf8(control.name);
                    const QString key = keyFor(name);
                    controls.insert(key, {control.id, !isInt});
                    items << QVariantMap{
                        {"key", key},
                        {"name", name},
                        {"type", isInt ? "int" : isBool ? "bool" : "menu"},
                        {"min", int(control.minimum)},
                        {"max", int(control.maximum)},
                        {"step", int(control.step)},
                        {"default", int(control.default_value)},
                        {"options", isMenu ? menuOptions(fd, control) : QVariantList()},
                    };
                }
                control.id |= V4L2_CTRL_FLAG_NEXT_CTRL;
            }
            state = readState(fd, controls);
            close(fd);
        } else {
            qWarning() << "cannot open the image controls of" << device << strerror(errno);
        }
        QMetaObject::invokeMethod(this, [=, this] {
            if (generation != m_generation)
                return;
            m_device = device;
            m_card = card;
            m_items = items;
            m_controls = controls;
            m_values = state.values;
            m_inactive = state.inactive;
            emit valuesChanged();
            emit loaded();
        }, Qt::QueuedConnection);
    });
}

void CameraControls::apply(const QVariantMap& values) {
    for (auto it = values.begin(); it != values.end(); ++it) {
        if (!m_controls.contains(it.key()))
            continue;
        m_values.insert(it.key(), it->toInt());
        m_pending.insert(it.key(), it->toInt());
    }
    emit valuesChanged();
    write();
}

void CameraControls::write() {
    if (m_writing || m_pending.isEmpty())
        return;
    m_writing = true;
    const QVariantMap pending = std::exchange(m_pending, {});
    m_pool.start([this, pending, device = m_device, controls = m_controls, generation = m_generation] {
        State state;
        const int fd = open(QFile::encodeName(device).constData(), O_RDWR | O_NONBLOCK | O_CLOEXEC);
        if (fd >= 0) {
            for (const bool choices : {true, false}) {
                for (auto it = pending.begin(); it != pending.end(); ++it) {
                    const Control known = controls.value(it.key());
                    if (known.isChoice != choices)
                        continue;
                    v4l2_query_ext_ctrl info = {};
                    info.id = known.id;
                    if (retryIoctl(fd, VIDIOC_QUERY_EXT_CTRL, &info) < 0 || (info.flags & V4L2_CTRL_FLAG_INACTIVE))
                        continue;
                    v4l2_control value = {known.id, it->toInt()};
                    if (retryIoctl(fd, VIDIOC_S_CTRL, &value) < 0)
                        qWarning() << "camera refused" << it.key() << it->toInt() << strerror(errno);
                }
            }
            state = readState(fd, controls);
            close(fd);
        }
        QMetaObject::invokeMethod(this, [=, this] {
            m_writing = false;
            if (generation == m_generation && !state.values.isEmpty()) {
                m_values = state.values;
                m_inactive = state.inactive;
                // Newer moves that are still waiting stay on screen.
                for (auto it = m_pending.begin(); it != m_pending.end(); ++it)
                    m_values.insert(it.key(), it.value());
                emit valuesChanged();
            }
            write();
        }, Qt::QueuedConnection);
    });
}
