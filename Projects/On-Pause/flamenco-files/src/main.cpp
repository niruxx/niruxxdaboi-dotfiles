#include "apps.h"
#include "fileops.h"
#include "foldermodel.h"
#include "places.h"
#include "shelltheme.h"
#include "thumbnails.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlExpression>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTimer>
#include <QSettings>
#include <QStandardPaths>
#include <QUrl>

namespace {

// The icon theme for app icons ("Open with"), so they match the rest of the
// desktop: the shell's App Theming choice, then the one Qt's platform theme
// found (KDE), then KDE's, GNOME's and GTK's settings, then any common theme.
bool themeInstalled(const QString &name)
{
    for (const QString &base : QIcon::themeSearchPaths())
        if (QFileInfo::exists(base + u'/' + name + QStringLiteral("/index.theme")))
            return true;
    return false;
}

QString readCommand(const QString &program, const QStringList &args)
{
    QProcess p;
    p.start(program, args);
    if (!p.waitForFinished(1500))
        return {};
    return QString::fromUtf8(p.readAllStandardOutput()).trimmed().remove(u'\'').remove(u'"');
}

void pickIconTheme(const ShellTheme &shell)
{
    QStringList wanted;
    QFile f(shell.settingsPath());
    if (f.open(QIODevice::ReadOnly))
        wanted << QJsonDocument::fromJson(f.readAll()).object().value("apps").toObject().value("iconTheme").toString();
    wanted << QIcon::themeName();
    const QString cfg = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    wanted << QSettings(cfg + QStringLiteral("/kdeglobals"), QSettings::IniFormat).value(QStringLiteral("Icons/Theme")).toString();
    if (!QStandardPaths::findExecutable(QStringLiteral("gsettings")).isEmpty())
        wanted << readCommand(QStringLiteral("gsettings"), {"get", "org.gnome.desktop.interface", "icon-theme"});
    for (const char *gtk : {"/gtk-4.0/settings.ini", "/gtk-3.0/settings.ini"})
        wanted << QSettings(cfg + QLatin1String(gtk), QSettings::IniFormat).value(QStringLiteral("Settings/gtk-icon-theme-name")).toString();
    wanted << QStringLiteral("breeze") << QStringLiteral("Adwaita") << QStringLiteral("Papirus") << QStringLiteral("hicolor");

    QString chosen;
    for (const QString &name : std::as_const(wanted)) {
        if (!name.isEmpty() && name != u"hicolor" && themeInstalled(name)) {
            chosen = name;
            break;
        }
    }
    if (!chosen.isEmpty())
        QIcon::setThemeName(chosen);
    // icons the theme lacks come from the other big one
    for (const QString &fallback : {QStringLiteral("Adwaita"), QStringLiteral("breeze"), QStringLiteral("hicolor")}) {
        if (fallback != chosen && themeInstalled(fallback)) {
            QIcon::setFallbackThemeName(fallback);
            break;
        }
    }
}

} // namespace

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("flamenco"));
    app.setApplicationName(QStringLiteral("files"));
    app.setApplicationDisplayName(QStringLiteral("Files"));
    app.setApplicationVersion(QStringLiteral(FLAMENCO_FILES_VERSION));
    // the Wayland app id, so the compositor and the shell's dock match it to the .desktop file
    app.setDesktopFileName(QStringLiteral("flamenco-files"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("flamenco-files"), QIcon(QStringLiteral(":/data/flamenco-files.svg"))));
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    // folders (or files, to show them selected) from the command line or a file:// URL
    QStringList open;
    QString select;
    for (const QString &arg : app.arguments().mid(1)) {
        if (arg.startsWith(u'-'))
            continue;
        const QUrl url(arg);
        const QString path = QFileInfo(url.isLocalFile() ? url.toLocalFile() : arg).absoluteFilePath();
        const QFileInfo fi(path);
        if (fi.isDir()) {
            open << QDir::cleanPath(path);
        } else if (fi.exists()) {
            open << fi.absolutePath();
            if (select.isEmpty())
                select = fi.absoluteFilePath();
        }
    }
    if (open.isEmpty())
        open << QDir::homePath();

    auto *shell = new ShellTheme(&app);
    pickIconTheme(*shell);
    auto *ops = new FileOps(&app);
    auto *places = new Places(&app);
    auto *apps = new Apps(&app);

    qmlRegisterType<FolderModel>("Flamenco.Backend", 1, 0, "FolderModel");
    qmlRegisterSingletonInstance("Flamenco.Backend", 1, 0, "Shell", shell);
    qmlRegisterSingletonInstance("Flamenco.Backend", 1, 0, "Ops", ops);
    qmlRegisterSingletonInstance("Flamenco.Backend", 1, 0, "Places", places);
    qmlRegisterSingletonInstance("Flamenco.Backend", 1, 0, "Apps", apps);

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("thumb"), new Thumbnails);
    engine.addImageProvider(QStringLiteral("appicon"), new AppIconProvider);
    engine.setInitialProperties({{"startPaths", open}, {"startSelect", select}});
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.loadFromModule("Flamenco.Files", "Main");

    // FLAMENCO_FILES_EVAL="js; js; …": run steps against the window, one every 700 ms
    // (development: drive the UI without a pointer, e.g. with the screenshot below)
    const QStringList steps = qEnvironmentVariable("FLAMENCO_FILES_EVAL").split(u';', Qt::SkipEmptyParts);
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

    // FLAMENCO_FILES_SCREENSHOT=out.png: save the window after it settles, then quit
    // (README screenshots; works with QT_QPA_PLATFORM=offscreen too)
    const QString shot = qEnvironmentVariable("FLAMENCO_FILES_SCREENSHOT");
    if (!shot.isEmpty()) {
        QTimer::singleShot(qEnvironmentVariableIntValue("FLAMENCO_FILES_SCREENSHOT_DELAY") > 0 ? qEnvironmentVariableIntValue("FLAMENCO_FILES_SCREENSHOT_DELAY") : 3000, &app, [&engine, shot] {
            if (auto *w = qobject_cast<QQuickWindow *>(engine.rootObjects().value(0)))
                w->grabWindow().save(shot);
            QCoreApplication::quit();
        });
    }

    return app.exec();
}
