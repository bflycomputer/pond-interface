#pragma once

#include <QDBusConnection>
#include <QDBusError>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>
#include <QObject>
#include <QLoggingCategory>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

Q_STATIC_LOGGING_CATEGORY(logFingerprint, "pond.system.fingerprint", QtWarningMsg)

// Drives fprintd directly so the reader stays armed for the whole lock and a
// touch unlocks without the keyboard. pam_fprintd cannot stand in: its verify
// window only opens once a password has been submitted. The device is claimed
// while active and verification restarts after every miss, up to maxMisses.
class Fingerprint : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool verifying READ verifying NOTIFY verifyingChanged)
    // "" while claiming, then "ready", "retry", "no-match", "blocked" or "error".
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)

public:
    explicit Fingerprint(QObject *parent = nullptr) : QObject(parent) {
        systemBus().connect(login1, login1Path, login1Manager, "PrepareForSleep", this, SLOT(preparingForSleep(bool)));
        // A lid close locks after the first PrepareForSleep has gone out, so
        // the signal alone would miss it; ask for the current state too.
        auto state = QDBusMessage::createMethodCall(login1, login1Path, propertiesInterface, "Get");
        state << QString(login1Manager) << QStringLiteral("PreparingForSleep");
        watch(state, [this](const QDBusPendingCall &call) {
            QDBusPendingReply<QDBusVariant> reply(call);
            if (reply.isValid())
                setSleeping(reply.value().variant().toBool());
        });
        m_rearm.setSingleShot(true);
        m_rearm.setInterval(rearmDelay);
        connect(&m_rearm, &QTimer::timeout, this, [this] {
            if (m_active && m_claimed && !m_verifying)
                verify();
        });
        m_notice.setSingleShot(true);
        m_notice.setInterval(noticeDelay);
        connect(&m_notice, &QTimer::timeout, this, [this] {
            if (m_verifying)
                setStatus("ready");
        });
        // Nothing is claimed here, so `available` can drive UI before a lock.
        watch(method(managerPath, managerInterface, "GetDefaultDevice"), [this](const QDBusPendingCall &call) {
            QDBusPendingReply<QDBusObjectPath> reply(call);
            if (reply.isError() || reply.value().path().isEmpty())
                return;
            qCDebug(logFingerprint) << "device" << reply.value().path();
            m_device = reply.value();
            systemBus().connect(service, reply.value().path(), deviceInterface, "VerifyStatus", this, SLOT(verifyStatus(QString,bool)));
            // PolicyKit admits an active session without a prompt, and only an
            // active session can be the one holding a lock.
            watch(device("ListEnrolledFingers", {QString()}), [this](const QDBusPendingCall &call) {
                QDBusPendingReply<QStringList> reply(call);
                if (reply.isError())
                    qCDebug(logFingerprint) << "no enrolled prints:" << reply.error().message();
                setAvailable(reply.isValid() && !reply.value().isEmpty());
            });
        });
    }
    ~Fingerprint() override {
        // fprintd drops the claim when the client vanishes, but stop the verify
        // first so the next claimant (sudo, polkit) finds an idle device. A
        // Claim still in flight lands after we are gone, so it gets its
        // Release right behind it.
        if (m_verifying)
            send("VerifyStop");
        if (m_claimed || m_claiming)
            send("Release");
    }
    bool available() const { return m_available; }
    bool active() const { return m_active; }
    bool verifying() const { return m_verifying; }
    QString status() const { return m_status; }
    void setActive(bool active) {
        if (active == m_active)
            return;
        m_active = active;
        if (active)
            arm();
        else
            stop();
        emit activeChanged();
    }

signals:
    void matched();
    void availableChanged();
    void activeChanged();
    void verifyingChanged();
    void statusChanged();

private slots:
    void preparingForSleep(bool preparing) {
        setSleeping(preparing);
    }
    void setSleeping(bool sleeping) {
        if (sleeping == m_sleeping)
            return;
        m_sleeping = sleeping;
        if (sleeping) {
            // Leave the claim and the run alone: cancelling and closing are USB
            // transactions, and one caught by the suspend never completes,
            // which leaves fprintd unable to open the reader again.
            m_rearm.stop();
            m_notice.stop();
            return;
        }
        // Nothing of the run survived the suspend; stop it while the reader
        // answers again, then begin anew.
        stop();
        arm();
    }
    void verifyStatus(const QString &result, bool done) {
        // A run that was stopped reports once more, and other clients' runs are
        // broadcast too; only a run we are waiting on counts.
        if (!m_verifying)
            return;
        qCDebug(logFingerprint) << "status" << result << done;
        if (result == "verify-match") {
            setVerifying(false);
            send("VerifyStop");
            emit matched();
        } else if (!done) {
            // The scan was unreadable; verification is still running.
            setStatus("retry");
        } else {
            setStatus(result == "verify-no-match" ? "no-match" : "error");
            setVerifying(false);
            const auto epoch = m_epoch;
            watch(device("VerifyStop"), [this, epoch, result](const QDBusPendingCall &call) {
                // Its final report has landed by the time the reply does.
                if (epoch != m_epoch)
                    return;
                if (result != "verify-no-match" || ++m_misses >= maxMisses)
                    fail(result == "verify-no-match" ? "blocked" : "error");
                else
                    m_rearm.start();
            });
        }
    }

private:
    template <typename Done>
    void watch(const QDBusMessage &call, Done done) {
        auto *watcher = new QDBusPendingCallWatcher(systemBus().asyncCall(call), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [watcher, done = std::move(done)] {
            watcher->deleteLater();
            done(*watcher);
        });
    }
    QDBusMessage device(const QString &method, const QVariantList &args = {}) const {
        auto call = QDBusMessage::createMethodCall(service, m_device.path(), deviceInterface, method);
        for (const auto &arg : args)
            call << arg;
        return call;
    }
    static QDBusMessage method(const QString &path, const QString &interface, const QString &method) {
        return QDBusMessage::createMethodCall(service, path, interface, method);
    }
    static QDBusConnection systemBus() { return QDBusConnection::systemBus(); }
    void send(const QString &method, const QVariantList &args = {}) {
        systemBus().asyncCall(device(method, args));
    }
    // The one place that decides to take the reader.
    void arm() {
        if (m_active && m_available && !m_sleeping)
            claim();
    }
    // Replies can land after stop() or fail() ran; m_epoch marks them stale.
    void claim() {
        if (!m_active || m_sleeping || m_claiming || m_claimed)
            return;
        m_claiming = true;
        const auto epoch = m_epoch;
        watch(device("Claim", {QString()}), [this, epoch](const QDBusPendingCall &call) {
            m_claiming = false;
            QDBusPendingReply<> reply(call);
            // stop() ran while this was in flight: fprintd may have completed
            // it anyway, and it would refuse this connection's next Claim.
            if (epoch != m_epoch) {
                if (!reply.isError())
                    send("Release");
                // Or wake got here first: the reader was given back, take it.
                arm();
                return;
            }
            // sudo or a polkit prompt may be holding the reader for a moment,
            // and right after resume it may not be back yet. Only PolicyKit
            // saying no is final.
            if (reply.isError()) {
                if (reply.error().name() != permissionDenied && ++m_claimRetries < maxClaimRetries) {
                    // A run cut short can leave fprintd holding a claim for
                    // this connection; Release is refused unless it is ours.
                    if (reply.error().name() == alreadyInUse && m_claimRetries == 1)
                        send("Release");
                    qCDebug(logFingerprint) << "claim failed, trying again:" << reply.error().message();
                    QTimer::singleShot(claimDelay, this, &Fingerprint::claim);
                } else {
                    qCWarning(logFingerprint) << "claim failed:" << reply.error().message();
                    fail("error");
                }
                return;
            }
            m_claimRetries = 0;
            m_claimed = true;
            if (!m_sleeping)
                verify();
        });
    }
    void verify() {
        const auto epoch = m_epoch;
        setVerifying(true);
        watch(device("VerifyStart", {QStringLiteral("any")}), [this, epoch](const QDBusPendingCall &call) {
            if (epoch != m_epoch || m_sleeping)
                return;
            QDBusPendingReply<> reply(call);
            if (reply.isError()) {
                if (reply.error().name() == noEnrolledPrints)
                    setAvailable(false);
                qCWarning(logFingerprint) << "verify failed:" << reply.error().message();
                release();
                if (m_available && m_restarts++ < maxRestarts)
                    QTimer::singleShot(restartDelay, this, &Fingerprint::arm);
                else
                    fail("error");
                return;
            }
            m_restarts = 0;
            qCDebug(logFingerprint) << "verifying";
            // Let a miss stay readable while the reader is already armed again.
            if (m_status == "no-match")
                m_notice.start();
            else
                setStatus("ready");
        });
    }
    void release() {
        ++m_epoch;
        m_rearm.stop();
        m_notice.stop();
        m_claimRetries = 0;
        if (m_verifying) {
            setVerifying(false);
            send("VerifyStop");
        }
        if (m_claimed) {
            m_claimed = false;
            send("Release");
        }
    }
    void stop() {
        release();
        m_misses = 0;
        m_restarts = 0;
        setStatus("");
    }
    // Gives the reader up until the next lock.
    void fail(const QString &status) {
        release();
        setStatus(status);
    }
    void setAvailable(bool available) {
        if (available != m_available) {
            m_available = available;
            emit availableChanged();
        }
        arm();
    }
    void setVerifying(bool verifying) {
        if (verifying != m_verifying) {
            m_verifying = verifying;
            emit verifyingChanged();
        }
    }
    void setStatus(const QString &status) {
        if (status != m_status) {
            m_status = status;
            emit statusChanged();
        }
    }

    static constexpr auto service = "net.reactivated.Fprint";
    static constexpr auto managerPath = "/net/reactivated/Fprint/Manager";
    static constexpr auto managerInterface = "net.reactivated.Fprint.Manager";
    static constexpr auto deviceInterface = "net.reactivated.Fprint.Device";
    static constexpr auto alreadyInUse = "net.reactivated.Fprint.Error.AlreadyInUse";
    static constexpr auto permissionDenied = "net.reactivated.Fprint.Error.PermissionDenied";
    static constexpr auto noEnrolledPrints = "net.reactivated.Fprint.Error.NoEnrolledPrints";
    static constexpr auto login1 = "org.freedesktop.login1";
    static constexpr auto login1Path = "/org/freedesktop/login1";
    static constexpr auto login1Manager = "org.freedesktop.login1.Manager";
    static constexpr auto propertiesInterface = "org.freedesktop.DBus.Properties";
    static constexpr int maxMisses = 3;
    static constexpr int maxClaimRetries = 10;
    static constexpr int claimDelay = 500;
    static constexpr int maxRestarts = 3;
    static constexpr int restartDelay = 1000;
    static constexpr int rearmDelay = 250;
    static constexpr int noticeDelay = 1500;

    QDBusObjectPath m_device;
    QTimer m_rearm;
    QTimer m_notice;
    bool m_available = false;
    bool m_active = false;
    bool m_sleeping = false;
    bool m_claiming = false;
    bool m_claimed = false;
    bool m_verifying = false;
    int m_epoch = 0;
    int m_claimRetries = 0;
    int m_restarts = 0;
    int m_misses = 0;
    QString m_status;
};
