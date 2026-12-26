#pragma once

#include <QMap>
#include <QObject>
#include <QThreadPool>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// The V4L2 image controls of one camera: brightness, exposure and so on. Works while the camera streams.
// Talking to a webcam can take tens of milliseconds, so all of it happens on a worker thread.
class CameraControls : public QObject {
    Q_OBJECT
    QML_ELEMENT
    // Name the camera reports. Empty until load() has finished.
    Q_PROPERTY(QString card READ card NOTIFY loaded)
    // One map per control: key, name, type ("int", "bool" or "menu"), min, max, step, default, options [{value, label}].
    Q_PROPERTY(QVariantList items READ items NOTIFY loaded)
    Q_PROPERTY(QVariantMap values READ values NOTIFY valuesChanged)
    // Keys that do nothing right now, such as the exposure time while exposure is automatic.
    Q_PROPERTY(QVariantMap inactive READ inactive NOTIFY valuesChanged)

public:
    explicit CameraControls(QObject* parent = nullptr);
    ~CameraControls() override;

    QString card() const { return m_card; }
    QVariantList items() const { return m_items; }
    QVariantMap values() const { return m_values; }
    QVariantMap inactive() const { return m_inactive; }

    Q_INVOKABLE void load(const QString& device);
    Q_INVOKABLE void clear();
    // Unknown and inactive keys are skipped. Switches and menus go first, since they unlock other controls.
    Q_INVOKABLE void apply(const QVariantMap& values);

signals:
    void loaded();
    void valuesChanged();

private:
    struct Control {
        quint32 id;
        bool isChoice;
    };
    struct State {
        QVariantMap values;
        QVariantMap inactive;
    };
    static State readState(int fd, const QMap<QString, Control>& controls);
    void write();

    QString m_device;
    QString m_card;
    QVariantList m_items;
    QVariantMap m_values;
    QVariantMap m_inactive;
    QMap<QString, Control> m_controls;
    // Set by the user but not sent yet. Fast slider moves collapse into the newest value.
    QVariantMap m_pending;
    bool m_writing = false;
    // Raised by load() and clear(), so late answers from a previous camera are ignored.
    int m_generation = 0;
    QThreadPool m_pool;
};
