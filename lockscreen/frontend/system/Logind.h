#pragma once

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusReply>
#include <QDBusUnixFileDescriptor>
#include <QFileInfo>
#include <QObject>
#include <QtQml/qqmlregistration.h>
#include <unistd.h>

class Logind : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool sleepInhibited READ sleepInhibited WRITE setSleepInhibited NOTIFY sleepInhibitedChanged)
    Q_PROPERTY(bool preparingForSleep READ preparingForSleep NOTIFY preparingForSleepChanged)
    // An immurok daemon is installed. niri publishes the lock as the session's
    // LockedHint, the daemon reads it and, when its sensor then matches, has
    // logind unlock the session, which arrives as unlockRequested().
    Q_PROPERTY(bool unlockAgent READ unlockAgent CONSTANT)

public:
    explicit Logind(QObject *parent = nullptr) : QObject(parent) {
        auto bus = QDBusConnection::systemBus();
        bus.connect(service, managerPath, managerInterface, "PrepareForSleep", this, SLOT(prepareForSleep(bool)));
        m_session = session();
        if (isSession(m_session)) {
            bus.connect(service, m_session.path(), sessionInterface, "Lock", this, SIGNAL(lockRequested()));
            bus.connect(service, m_session.path(), sessionInterface, "Unlock", this, SIGNAL(unlockRequested()));
        }
    }
    bool sleepInhibited() const { return m_inhibitor.isValid(); }
    bool preparingForSleep() const { return m_preparingForSleep; }
    // The socket stays whether or not the daemon is running.
    bool unlockAgent() const { return QFileInfo::exists(QStringLiteral("/run/immurok/pam.sock")); }
    void setSleepInhibited(bool inhibited) {
        if (inhibited == sleepInhibited())
            return;
        if (inhibited) {
            auto call = QDBusMessage::createMethodCall(service, managerPath, managerInterface, "Inhibit");
            call << "sleep" << "Pond" << "Lock before sleep" << "delay";
            m_inhibitor = QDBusReply<QDBusUnixFileDescriptor>(QDBusConnection::systemBus().call(call)).value();
        } else {
            m_inhibitor = {};
        }
        emit sleepInhibitedChanged();
    }

signals:
    void sleepInhibitedChanged();
    void preparingForSleepChanged();
    void lockRequested();
    void unlockRequested();

private slots:
    void prepareForSleep(bool preparing) {
        m_preparingForSleep = preparing;
        emit preparingForSleepChanged();
    }

private:
    // The session this process belongs to. "auto" answers only for a caller
    // inside the session's cgroup, which a compositor started as a user unit
    // is not (niri on NixOS): the display manager's id stands in, and after
    // that the user's graphical session.
    static QDBusObjectPath session() {
        QDBusObjectPath path = getSession(QStringLiteral("auto"));
        if (!isSession(path))
            path = getSession(QString::fromLocal8Bit(qgetenv("XDG_SESSION_ID")));
        if (isSession(path))
            return path;
        auto call = QDBusMessage::createMethodCall(service, QStringLiteral("/org/freedesktop/login1/user/_") + QString::number(getuid()), propertiesInterface, "Get");
        call << QString(userInterface) << QStringLiteral("Display");
        QDBusReply<QDBusVariant> reply = systemBus().call(call);
        if (reply.isValid()) {
            QString id;
            QDBusArgument argument = reply.value().variant().value<QDBusArgument>();
            argument.beginStructure();
            argument >> id >> path;
            argument.endStructure();
        }
        return path;
    }
    static QDBusObjectPath getSession(const QString &id) {
        if (id.isEmpty())
            return {};
        auto call = QDBusMessage::createMethodCall(service, managerPath, managerInterface, "GetSession");
        call << id;
        QDBusReply<QDBusObjectPath> reply = systemBus().call(call);
        return reply.isValid() ? reply.value() : QDBusObjectPath();
    }
    // A user with no graphical session has "/" for one.
    static bool isSession(const QDBusObjectPath &path) {
        const QString value = path.path();
        return !value.isEmpty() && value != QLatin1String("/");
    }
    static QDBusConnection systemBus() { return QDBusConnection::systemBus(); }

    static constexpr auto service = "org.freedesktop.login1";
    static constexpr auto managerPath = "/org/freedesktop/login1";
    static constexpr auto managerInterface = "org.freedesktop.login1.Manager";
    static constexpr auto sessionInterface = "org.freedesktop.login1.Session";
    static constexpr auto userInterface = "org.freedesktop.login1.User";
    static constexpr auto propertiesInterface = "org.freedesktop.DBus.Properties";
    QDBusUnixFileDescriptor m_inhibitor;
    QDBusObjectPath m_session;
    bool m_preparingForSleep = false;
};
