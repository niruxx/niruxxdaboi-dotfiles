#include "app.h"

#include <QClipboard>
#include <QCoreApplication>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QMimeDatabase>
#include <QProcess>
#include <QSettings>
#include <QStandardPaths>
#include <QUrl>

namespace {
constexpr int maxRecent = 24;
}

App::App(QObject *parent)
    : QObject(parent)
{
    QSettings s;
    m_recent = s.value(QStringLiteral("recent/files")).toStringList();
}

QString App::homePath() const
{
    return QDir::homePath();
}

QString App::version() const
{
    return QCoreApplication::applicationVersion();
}

void App::addRecent(const QString &path)
{
    if (path.isEmpty())
        return;
    m_recent.removeAll(path);
    m_recent.prepend(path);
    while (m_recent.size() > maxRecent)
        m_recent.removeLast();
    QSettings().setValue(QStringLiteral("recent/files"), m_recent);
    emit recentChanged();
}

void App::removeRecent(const QString &path)
{
    if (m_recent.removeAll(path) == 0)
        return;
    QSettings().setValue(QStringLiteral("recent/files"), m_recent);
    emit recentChanged();
}

void App::clearRecent()
{
    m_recent.clear();
    QSettings().remove(QStringLiteral("recent/files"));
    emit recentChanged();
}

bool App::exists(const QString &path) const
{
    return !path.isEmpty() && QFileInfo::exists(path);
}

bool App::isDir(const QString &path) const
{
    return QFileInfo(path).isDir();
}

QString App::fileName(const QString &path) const
{
    return QFileInfo(path).fileName();
}

QString App::parentOf(const QString &path) const
{
    return QFileInfo(path).absolutePath();
}

QString App::prettyPath(const QString &path) const
{
    const QString home = QDir::homePath();
    if (path == home)
        return QStringLiteral("~");
    if (path.startsWith(home + u'/'))
        return u'~' + path.mid(home.size());
    return path;
}

QString App::toLocalPath(const QUrl &url) const
{
    return url.isLocalFile() ? url.toLocalFile() : url.toString();
}

QUrl App::toUrl(const QString &path) const
{
    return QUrl::fromLocalFile(path);
}

QString App::kindFor(const QString &path)
{
    const QFileInfo fi(path);
    if (fi.isDir())
        return QStringLiteral("folder");
    static QMimeDatabase db;
    const QMimeType mime = db.mimeTypeForFile(fi, QMimeDatabase::MatchExtension);
    const QString name = mime.name();
    if (name.startsWith(QLatin1String("image/")))
        return QStringLiteral("image");
    if (name == QLatin1String("text/markdown") || name == QLatin1String("text/x-readme"))
        return QStringLiteral("markdown");
    if (name.contains(QLatin1String("json")) || name.contains(QLatin1String("xml")) || name.contains(QLatin1String("yaml"))
        || name.contains(QLatin1String("toml")) || fi.suffix() == QLatin1String("conf") || fi.suffix() == QLatin1String("ini")
        || fi.suffix() == QLatin1String("kdl"))
        return QStringLiteral("config");
    if (name.startsWith(QLatin1String("text/x-")) || name.contains(QLatin1String("script")) || name.contains(QLatin1String("source")))
        return QStringLiteral("code");
    if (mime.inherits(QStringLiteral("text/plain")))
        return QStringLiteral("text");
    return QStringLiteral("file");
}

QString App::createFile(const QString &folder, const QString &name) const
{
    const QString n = name.trimmed();
    if (n.isEmpty() || n.contains(u'/'))
        return tr("Names can't be empty or contain “/”");
    const QString path = folder + u'/' + n;
    if (QFileInfo::exists(path))
        return tr("“%1” already exists").arg(n);
    QFile f(path);
    if (!f.open(QIODevice::WriteOnly | QIODevice::NewOnly))
        return f.errorString();
    return {};
}

QString App::createFolder(const QString &folder, const QString &name) const
{
    const QString n = name.trimmed();
    if (n.isEmpty() || n.contains(u'/'))
        return tr("Names can't be empty or contain “/”");
    if (QFileInfo::exists(folder + u'/' + n))
        return tr("“%1” already exists").arg(n);
    return QDir(folder).mkdir(n) ? QString() : tr("Couldn't create “%1”").arg(n);
}

void App::showInFiles(const QString &path) const
{
    // Flamenco Files selects a file passed to it; otherwise open the folder
    if (!QStandardPaths::findExecutable(QStringLiteral("flamenco-files")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("flamenco-files"), {path});
        return;
    }
    const QFileInfo fi(path);
    QDesktopServices::openUrl(QUrl::fromLocalFile(fi.isDir() ? path : fi.absolutePath()));
}

void App::openTerminal(const QString &folder, const QString &terminal) const
{
    QString term = terminal.isEmpty() ? QStringLiteral("kitty") : terminal;
    if (QStandardPaths::findExecutable(term).isEmpty()) {
        for (const char *t : {"kitty", "foot", "alacritty", "ghostty", "wezterm", "konsole", "gnome-terminal", "xterm"}) {
            if (!QStandardPaths::findExecutable(QLatin1String(t)).isEmpty()) {
                term = QLatin1String(t);
                break;
            }
        }
    }
    QProcess p;
    p.setProgram(term);
    p.setWorkingDirectory(folder.isEmpty() ? QDir::homePath() : folder);
    p.startDetached();
}

void App::openExternally(const QString &path) const
{
    QDesktopServices::openUrl(QUrl::fromLocalFile(path));
}

void App::newWindow(const QStringList &paths) const
{
    QProcess::startDetached(QCoreApplication::applicationFilePath(), QStringList{QStringLiteral("--new-window")} + paths);
}

void App::copyText(const QString &text) const
{
    QGuiApplication::clipboard()->setText(text);
}

QStringList App::session() const
{
    QStringList out;
    for (const QString &p : QSettings().value(QStringLiteral("session/files")).toStringList())
        if (QFileInfo(p).isFile())
            out << p;
    return out;
}

int App::sessionCurrent() const
{
    return QSettings().value(QStringLiteral("session/current"), 0).toInt();
}

void App::saveSession(const QStringList &paths, int current)
{
    QSettings s;
    s.setValue(QStringLiteral("session/files"), paths);
    s.setValue(QStringLiteral("session/current"), current);
}

void App::receive(const QStringList &paths)
{
    emit openRequested(paths);
}

// ── FileTree ──

FileTree::FileTree(QObject *parent)
    : QFileSystemModel(parent)
{
    setReadOnly(true);
    setFilter(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::AllDirs);
    setResolveSymlinks(true);
}

void FileTree::setFolder(const QString &path)
{
    const QString clean = path.isEmpty() ? QString() : QDir::cleanPath(path);
    if (clean == m_folder)
        return;
    m_folder = clean;
    if (!clean.isEmpty())
        setRootPath(clean);
    emit folderChanged();
}

QModelIndex FileTree::folderIndex() const
{
    return m_folder.isEmpty() ? QModelIndex() : index(m_folder);
}

bool FileTree::showHidden() const
{
    return filter() & QDir::Hidden;
}

void FileTree::setShowHidden(bool show)
{
    if (show == showHidden())
        return;
    setFilter(show ? filter() | QDir::Hidden : filter() & ~QDir::Hidden);
    emit showHiddenChanged();
}

QVariant FileTree::data(const QModelIndex &idx, int role) const
{
    if (role == IsDirRole)
        return isDir(idx);
    if (role == KindRole) {
        if (isDir(idx))
            return QStringLiteral("folder");
        return App::kindFor(filePath(idx));
    }
    return QFileSystemModel::data(idx, role);
}

QHash<int, QByteArray> FileTree::roleNames() const
{
    auto r = QFileSystemModel::roleNames();
    r.insert(IsDirRole, "isDir");
    r.insert(KindRole, "kind");
    return r;
}
