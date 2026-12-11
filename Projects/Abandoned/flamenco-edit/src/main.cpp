#include "app.h"
#include "document.h"
#include "linegutter.h"
#include "shelltheme.h"

#include <QDir>
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QLocalServer>
#include <QLocalSocket>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlExpression>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTimer>
#include <QUrl>

#include <unistd.h>

namespace {

QString serverName()
{
    return QStringLiteral("flamenco-edit-%1").arg(getuid());
}

// already running: hand the files to that window and stop
bool sendToRunning(const QStringList &paths)
{
    QLocalSocket sock;
    sock.connectToServer(serverName());
    if (!sock.waitForConnected(300))
        return false;
    QByteArray msg = paths.isEmpty() ? QByteArray("\n") : paths.join(u'\n').toUtf8();
    sock.write(msg);
    sock.flush();
    sock.waitForBytesWritten(1000);
    sock.disconnectFromServer();
    return true;
}

} // namespace

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("flamenco"));
    app.setApplicationName(QStringLiteral("edit"));
    app.setApplicationDisplayName(QStringLiteral("Edit"));
    app.setApplicationVersion(QStringLiteral(FLAMENCO_EDIT_VERSION));
    // the Wayland app id, so the compositor and the shell's dock match it to the .desktop file
    app.setDesktopFileName(QStringLiteral("flamenco-edit"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("flamenco-edit"), QIcon::fromTheme(QStringLiteral("accessories-text-editor"))));
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    // files from the command line or file:// URLs; "file:12" opens at a line
    QStringList open;
    bool newWindow = false;
    for (const QString &arg : app.arguments().mid(1)) {
        if (arg == QLatin1String("--new-window") || arg == QLatin1String("-n")) {
            newWindow = true;
            continue;
        }
        if (arg.startsWith(u'-'))
            continue;
        const QUrl url(arg);
        open << QFileInfo(url.isLocalFile() ? url.toLocalFile() : arg).absoluteFilePath();
    }

    const bool screenshot = !qEnvironmentVariableIsEmpty("FLAMENCO_EDIT_SCREENSHOT");
    if (!newWindow && !screenshot && sendToRunning(open))
        return 0;

    auto *shell = new ShellTheme(&app);
    auto *helper = new App(&app);

    // the first window answers later launches
    auto *server = new QLocalServer(&app);
    if (!newWindow && !screenshot) {
        QLocalServer::removeServer(serverName());
        server->listen(serverName());
        QObject::connect(server, &QLocalServer::newConnection, &app, [server, helper] {
            while (QLocalSocket *s = server->nextPendingConnection()) {
                QObject::connect(s, &QLocalSocket::disconnected, s, &QObject::deleteLater);
                QObject::connect(s, &QLocalSocket::readyRead, s, [s, helper] {
                    const QStringList paths = QString::fromUtf8(s->readAll()).split(u'\n', Qt::SkipEmptyParts);
                    helper->receive(paths);
                });
            }
        });
    }

    qmlRegisterType<Document>("Flamenco.Backend", 1, 0, "Document");
    qmlRegisterType<LineGutter>("Flamenco.Backend", 1, 0, "LineGutter");
    qmlRegisterType<FileTree>("Flamenco.Backend", 1, 0, "FileTree");
    qmlRegisterSingletonInstance("Flamenco.Backend", 1, 0, "Shell", shell);
    qmlRegisterSingletonInstance("Flamenco.Backend", 1, 0, "App", helper);

    QQmlApplicationEngine engine;
    // a fresh window (--new-window) doesn't take the last session along
    engine.setInitialProperties({{"startFiles", open}, {"restoreSession", !newWindow && !screenshot}});
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.loadFromModule("Flamenco.Edit", "Main");

    // FLAMENCO_EDIT_EVAL="js; js; …": run steps against the window, one every 700 ms
    // (development: drive the UI without a pointer, e.g. with the screenshot below)
    const QStringList steps = qEnvironmentVariable("FLAMENCO_EDIT_EVAL").split(u';', Qt::SkipEmptyParts);
    for (int i = 0; i < steps.size(); ++i) {
        QTimer::singleShot(1200 + i * 700, &app, [&engine, step = steps.at(i)] {
            QObject *root = engine.rootObjects().value(0);
            QQmlExpression expr(qmlContext(root), root, step);
            const QVariant v = expr.evaluate();
            if (expr.hasError())
                qWarning() << "eval:" << step << expr.error().toString();
            else
                qInfo() << "eval:" << step << "→" << v;
        });
    }

    // FLAMENCO_EDIT_SCREENSHOT=out.png: save the window after it settles, then quit
    // (README screenshots; works with QT_QPA_PLATFORM=offscreen too)
    if (screenshot) {
        const int delay = qEnvironmentVariableIntValue("FLAMENCO_EDIT_SCREENSHOT_DELAY");
        QTimer::singleShot(delay > 0 ? delay : 3000, &app, [&engine] {
            if (auto *w = qobject_cast<QQuickWindow *>(engine.rootObjects().value(0)))
                w->grabWindow().save(qEnvironmentVariable("FLAMENCO_EDIT_SCREENSHOT"));
            QCoreApplication::quit();
        });
    }

    return app.exec();
}
