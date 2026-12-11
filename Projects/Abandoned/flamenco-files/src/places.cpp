#include "places.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QUrl>

Places::Places(QObject *parent)
    : QObject(parent)
{
    const QString home = QDir::homePath();
    m_standard.append(QVariantMap{{"name", tr("Home")}, {"path", home}, {"icon", "home"}});
    const QList<QPair<QStandardPaths::StandardLocation, QString>> xdg{
        {QStandardPaths::DesktopLocation, "desktop_windows"},
        {QStandardPaths::DocumentsLocation, "description"},
        {QStandardPaths::DownloadLocation, "download"},
        {QStandardPaths::MusicLocation, "music_note"},
        {QStandardPaths::PicturesLocation, "image"},
        {QStandardPaths::MoviesLocation, "movie"},
    };
    m_icons.insert(home, QStringLiteral("home"));
    for (const auto &[loc, icon] : xdg) {
        const QString p = QStandardPaths::writableLocation(loc);
        if (p.isEmpty() || p == home)
            continue;
        m_icons.insert(p, icon);
        if (QFileInfo(p).isDir())
            m_standard.append(QVariantMap{{"name", QFileInfo(p).fileName()}, {"path", p}, {"icon", icon}});
    }
    m_icons.insert(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/Trash/files"), QStringLiteral("delete"));
    m_icons.insert(home + QStringLiteral("/Templates"), QStringLiteral("note_stack"));
    m_icons.insert(home + QStringLiteral("/Public"), QStringLiteral("folder_shared"));
    m_icons.insert(QStringLiteral("/"), QStringLiteral("hard_drive"));

    loadBookmarks();
    QDir().mkpath(QFileInfo(bookmarksFile()).absolutePath());
    m_watcher.addPath(QFileInfo(bookmarksFile()).absolutePath());
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, &Places::loadBookmarks);

    m_poll.setInterval(4000);
    connect(&m_poll, &QTimer::timeout, this, &Places::refreshDrives);
    m_poll.start();
    refreshDrives();
}

QString Places::iconFor(const QString &path) const
{
    return m_icons.value(path);
}

QString Places::bookmarksFile() const
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/gtk-3.0/bookmarks");
}

void Places::loadBookmarks()
{
    QVariantList list;
    QFile f(bookmarksFile());
    if (f.open(QIODevice::ReadOnly)) {
        const auto lines = QString::fromUtf8(f.readAll()).split(u'\n', Qt::SkipEmptyParts);
        for (const QString &line : lines) {
            const qsizetype sp = line.indexOf(u' ');
            const QUrl url(sp < 0 ? line : line.left(sp));
            if (!url.isLocalFile())
                continue;
            const QString path = QDir::cleanPath(url.toLocalFile());
            const QString label = sp < 0 ? QString() : line.mid(sp + 1).trimmed();
            list.append(QVariantMap{{"name", label.isEmpty() ? QFileInfo(path).fileName() : label},
                                    {"path", path},
                                    {"icon", m_icons.value(path, QStringLiteral("folder"))},
                                    {"exists", QFileInfo(path).isDir()}});
        }
    }
    if (list != m_bookmarks) {
        m_bookmarks = list;
        emit bookmarksChanged();
    }
}

void Places::saveBookmarks()
{
    QStringList lines;
    for (const QVariant &v : std::as_const(m_bookmarks)) {
        const QVariantMap b = v.toMap();
        const QString path = b.value("path").toString();
        const QString name = b.value("name").toString();
        QString line = QString::fromUtf8(QUrl::fromLocalFile(path).toEncoded());
        if (name != QFileInfo(path).fileName())
            line += u' ' + name;
        lines << line;
    }
    QDir().mkpath(QFileInfo(bookmarksFile()).absolutePath());
    QFile f(bookmarksFile());
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate))
        f.write((lines.join(u'\n') + u'\n').toUtf8());
    emit bookmarksChanged();
}

bool Places::isBookmarked(const QString &path) const
{
    for (const QVariant &v : m_bookmarks)
        if (v.toMap().value("path").toString() == path)
            return true;
    return false;
}

void Places::addBookmark(const QString &path)
{
    if (isBookmarked(path))
        return;
    m_bookmarks.append(QVariantMap{{"name", QFileInfo(path).fileName()}, {"path", path}, {"icon", m_icons.value(path, QStringLiteral("folder"))}, {"exists", true}});
    saveBookmarks();
}

void Places::removeBookmark(const QString &path)
{
    for (int i = 0; i < m_bookmarks.size(); ++i) {
        if (m_bookmarks.at(i).toMap().value("path").toString() == path) {
            m_bookmarks.removeAt(i);
            saveBookmarks();
            return;
        }
    }
}

void Places::moveBookmark(int from, int to)
{
    if (from < 0 || to < 0 || from >= m_bookmarks.size() || to >= m_bookmarks.size() || from == to)
        return;
    m_bookmarks.move(from, to);
    saveBookmarks();
}

void Places::refreshDrives()
{
    if (m_polling)
        return;
    m_polling = true;

    auto *p = new QProcess(this);
    connect(p, &QProcess::finished, this, [this, p] {
        p->deleteLater();
        m_polling = false;
        QVariantList drives;

        const QStorageInfo root = QStorageInfo::root();
        drives.append(QVariantMap{{"name", tr("File system")}, {"path", "/"}, {"device", ""}, {"icon", "hard_drive"},
                                  {"mounted", true}, {"removable", false},
                                  {"used", double(root.bytesTotal() - root.bytesAvailable())}, {"total", double(root.bytesTotal())}});

        // lsblk --json: block devices with partitions under "children"
        const QJsonArray devices = QJsonDocument::fromJson(p->readAllStandardOutput()).object().value("blockdevices").toArray();
        std::function<void(const QJsonArray &, bool)> walk = [&](const QJsonArray &arr, bool parentRemovable) {
            for (const QJsonValue &v : arr) {
                const QJsonObject d = v.toObject();
                const bool removable = parentRemovable || d.value("rm").toBool() || d.value("hotplug").toBool();
                walk(d.value("children").toArray(), removable);
                const QString fs = d.value("fstype").toString();
                if (fs.isEmpty() || fs == u"swap" || fs == u"crypto_LUKS" || fs == u"LVM2_member")
                    continue;
                QString mountPoint;
                for (const QJsonValue &m : d.value("mountpoints").toArray())
                    if (m.isString() && !m.toString().isEmpty()) {
                        mountPoint = m.toString();
                        break;
                    }
                // system partitions (/, /boot, /home …) aren't drives to browse
                const bool userMount = mountPoint.startsWith(u"/run/media/") || mountPoint.startsWith(u"/media/") || mountPoint.startsWith(u"/mnt");
                if (!mountPoint.isEmpty() && !userMount)
                    continue;
                if (mountPoint.isEmpty() && !removable && d.value("type").toString() != u"part")
                    continue;
                const QString label = d.value("label").toString();
                QVariantMap drive{
                    {"name", !label.isEmpty() ? label : tr("%1 drive").arg(d.value("size").toString())},
                    {"path", mountPoint},
                    {"device", d.value("path").toString()},
                    {"icon", removable ? "usb" : "hard_drive"},
                    {"mounted", !mountPoint.isEmpty()},
                    {"removable", removable},
                };
                if (!mountPoint.isEmpty()) {
                    const QStorageInfo st(mountPoint);
                    drive["used"] = double(st.bytesTotal() - st.bytesAvailable());
                    drive["total"] = double(st.bytesTotal());
                }
                drives.append(drive);
            }
        };
        walk(devices, false);

        if (drives != m_drives) {
            m_drives = drives;
            emit drivesChanged();
        }
    });
    p->start(QStringLiteral("lsblk"), {"--json", "-o", "NAME,PATH,LABEL,SIZE,FSTYPE,MOUNTPOINTS,RM,HOTPLUG,TYPE"});
}

void Places::udisks(const QStringList &args, const QString &failMessage, bool navigate)
{
    auto *p = new QProcess(this);
    connect(p, &QProcess::finished, this, [=, this](int code) {
        p->deleteLater();
        const QString out = QString::fromUtf8(p->readAllStandardOutput());
        if (code != 0) {
            const QString err = QString::fromUtf8(p->readAllStandardError()).trimmed();
            emit failed(err.isEmpty() ? failMessage : failMessage + QStringLiteral(": ") + err.split(u'\n').last());
        } else if (navigate) {
            // "Mounted /dev/sdb1 at /run/media/me/STICK"
            static const QRegularExpression re(QStringLiteral(" at (.+?)\\.?\\s*$"));
            const auto m = re.match(out.trimmed());
            if (m.hasMatch())
                emit mounted(m.captured(1));
        }
        refreshDrives();
    });
    p->start(QStringLiteral("udisksctl"), args);
}

void Places::mount(const QString &device)
{
    udisks({"mount", "-b", device, "--no-user-interaction"}, tr("Couldn't mount the drive"), true);
}

void Places::unmount(const QString &device)
{
    udisks({"unmount", "-b", device, "--no-user-interaction"}, tr("Couldn't unmount the drive (is a file on it still open?)"), false);
}

void Places::eject(const QString &device)
{
    // unmount, then power off the whole disk so it's safe to pull
    auto *p = new QProcess(this);
    connect(p, &QProcess::finished, this, [=, this](int code) {
        p->deleteLater();
        if (code != 0) {
            emit failed(tr("Couldn't unmount the drive (is a file on it still open?)"));
            refreshDrives();
            return;
        }
        udisks({"power-off", "-b", device, "--no-user-interaction"}, tr("Unmounted, but couldn't power off the drive"), false);
    });
    p->start(QStringLiteral("udisksctl"), {"unmount", "-b", device, "--no-user-interaction"});
}
