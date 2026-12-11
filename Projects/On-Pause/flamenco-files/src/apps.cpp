#include "apps.h"

#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QIcon>
#include <QLocale>
#include <QMimeDatabase>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QUrl>

namespace {

QStringList applicationDirs()
{
    // most specific first: user apps override system ones with the same id
    QStringList dirs{QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/applications")};
    QString data = qEnvironmentVariable("XDG_DATA_DIRS");
    if (data.isEmpty())
        data = QStringLiteral("/usr/local/share:/usr/share");
    for (const QString &d : data.split(u':', Qt::SkipEmptyParts))
        dirs << d + QStringLiteral("/applications");
    dirs << QDir::homePath() + QStringLiteral("/.local/share/flatpak/exports/share/applications")
         << QStringLiteral("/var/lib/flatpak/exports/share/applications");
    dirs.removeDuplicates();
    return dirs;
}

// [Desktop Entry] keys; QSettings can't be used, it splits values on commas
QHash<QString, QString> readEntry(const QString &file)
{
    QHash<QString, QString> out;
    QFile f(file);
    if (!f.open(QIODevice::ReadOnly))
        return out;
    bool inEntry = false;
    const QString lang = QLocale().name();
    const QString shortLang = lang.section(u'_', 0, 0);
    while (!f.atEnd()) {
        const QString line = QString::fromUtf8(f.readLine()).trimmed();
        if (line.startsWith(u'[')) {
            inEntry = line == u"[Desktop Entry]";
            continue;
        }
        if (!inEntry || line.startsWith(u'#'))
            continue;
        const qsizetype eq = line.indexOf(u'=');
        if (eq < 0)
            continue;
        QString key = line.left(eq).trimmed();
        const QString value = line.mid(eq + 1).trimmed();
        // localized names win over the plain one
        if (key == QStringLiteral("Name[%1]").arg(lang) || key == QStringLiteral("Name[%1]").arg(shortLang)) {
            out.insert(QStringLiteral("Name"), value);
            out.insert(QStringLiteral("_localized"), QStringLiteral("1"));
            continue;
        }
        if (key == u"Name" && out.contains(QStringLiteral("_localized")))
            continue;
        if (!key.contains(u'['))
            out.insert(key, value);
    }
    return out;
}

QStringList mimeappsFiles()
{
    const QString cfg = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    QStringList files{cfg + QStringLiteral("/mimeapps.list")};
    for (const QString &d : applicationDirs())
        files << d + QStringLiteral("/mimeapps.list");
    return files;
}

} // namespace

Apps::Apps(QObject *parent)
    : QObject(parent)
{
}

void Apps::scan()
{
    // installs come and go; rescanning a few hundred small files is cheap
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    if (!m_apps.isEmpty() && now - m_scannedAt < 30000)
        return;
    m_scannedAt = now;
    m_apps.clear();
    for (const QString &dir : applicationDirs()) {
        QDirIterator it(dir, {QStringLiteral("*.desktop")}, QDir::Files, QDirIterator::Subdirectories);
        while (it.hasNext()) {
            const QString file = it.next();
            // the id: path below applications/, with / → -
            const QString id = file.mid(dir.size() + 1).replace(u'/', u'-');
            if (m_apps.contains(id))
                continue;
            const auto e = readEntry(file);
            DesktopApp app;
            app.id = id;
            if (e.value("Type") != u"Application" || e.value("NoDisplay") == u"true" || e.value("Hidden") == u"true" || e.value("Exec").isEmpty()) {
                m_apps.insert(id, app); // a hidden entry still shadows lower ones
                continue;
            }
            app.name = e.value("Name");
            app.icon = e.value("Icon");
            app.exec = e.value("Exec");
            app.terminal = e.value("Terminal") == u"true";
            app.mimeTypes = e.value("MimeType").split(u';', Qt::SkipEmptyParts);
            m_apps.insert(id, app);
        }
    }
}

QString Apps::defaultFor(const QString &mime)
{
    for (const QString &file : mimeappsFiles()) {
        QFile f(file);
        if (!f.open(QIODevice::ReadOnly))
            continue;
        bool inDefaults = false;
        while (!f.atEnd()) {
            const QString line = QString::fromUtf8(f.readLine()).trimmed();
            if (line.startsWith(u'[')) {
                inDefaults = line == u"[Default Applications]";
                continue;
            }
            if (inDefaults && line.startsWith(mime + u'=')) {
                for (const QString &id : line.mid(mime.size() + 1).split(u';', Qt::SkipEmptyParts))
                    if (m_apps.contains(id) && !m_apps.value(id).exec.isEmpty())
                        return id;
            }
        }
    }
    return {};
}

QVariantList Apps::appsFor(const QString &mime)
{
    scan();
    const QMimeType mt = QMimeDatabase().mimeTypeForName(mime);
    QStringList accepted{mime};
    accepted << mt.allAncestors();
    QString def = defaultFor(mime);
    for (int i = 1; def.isEmpty() && i < accepted.size(); ++i)
        def = defaultFor(accepted.at(i));

    QList<QPair<int, DesktopApp>> ranked;
    for (const DesktopApp &a : std::as_const(m_apps)) {
        if (a.exec.isEmpty())
            continue;
        int rank = -1;
        for (int i = 0; i < accepted.size(); ++i) {
            if (a.mimeTypes.contains(accepted.at(i))) {
                rank = i;
                break;
            }
        }
        if (a.id == def)
            rank = -100;
        else if (rank < 0)
            continue;
        ranked.append({rank, a});
    }
    std::sort(ranked.begin(), ranked.end(), [](const auto &x, const auto &y) {
        return x.first != y.first ? x.first < y.first : x.second.name.compare(y.second.name, Qt::CaseInsensitive) < 0;
    });
    QVariantList out;
    for (const auto &[rank, a] : ranked)
        out.append(QVariantMap{{"id", a.id}, {"name", a.name}, {"icon", a.icon}, {"isDefault", a.id == def}});
    return out;
}

QVariantList Apps::allApps()
{
    scan();
    QList<DesktopApp> list;
    for (const DesktopApp &a : std::as_const(m_apps))
        if (!a.exec.isEmpty())
            list << a;
    std::sort(list.begin(), list.end(), [](const auto &x, const auto &y) { return x.name.compare(y.name, Qt::CaseInsensitive) < 0; });
    QVariantList out;
    for (const DesktopApp &a : list)
        out.append(QVariantMap{{"id", a.id}, {"name", a.name}, {"icon", a.icon}, {"isDefault", false}});
    return out;
}

bool Apps::launch(const QString &id, const QStringList &paths)
{
    scan();
    const DesktopApp app = m_apps.value(id);
    if (app.exec.isEmpty()) {
        emit failed(tr("Couldn't find that app"));
        return false;
    }
    const QStringList tokens = QProcess::splitCommand(app.exec);
    QList<QStringList> runs;

    // %f / %u take one file each (so the app starts once per file); %F / %U take them all
    bool single = false;
    for (const QString &t : tokens)
        if (t == u"%f" || t == u"%u")
            single = true;
    const QList<QStringList> batches = single ? [&] {
        QList<QStringList> b;
        for (const QString &p : paths)
            b << QStringList{p};
        return b;
    }() : QList<QStringList>{paths};

    for (const QStringList &batch : batches) {
        QStringList args;
        bool placed = false;
        for (const QString &t : tokens) {
            if (t == u"%f" || t == u"%F") {
                args << batch;
                placed = true;
            } else if (t == u"%u" || t == u"%U") {
                for (const QString &p : batch)
                    args << QString::fromUtf8(QUrl::fromLocalFile(p).toEncoded());
                placed = true;
            } else if (t == u"%i") {
                if (!app.icon.isEmpty())
                    args << "--icon" << app.icon;
            } else if (t == u"%c") {
                args << app.name;
            } else if (t == u"%k" || (t.size() == 2 && t.startsWith(u'%'))) {
                // deprecated / unknown codes are dropped
            } else {
                args << QString(t).replace(QStringLiteral("%%"), QStringLiteral("%"));
            }
        }
        if (!placed)
            args << batch;
        runs << args;
    }

    bool ok = true;
    for (QStringList args : runs) {
        const QString prog = args.takeFirst();
        const QString dir = paths.isEmpty() ? QDir::homePath() : QFileInfo(paths.first()).absolutePath();
        ok = QProcess::startDetached(prog, args, dir) && ok;
    }
    if (!ok)
        emit failed(tr("Couldn't start %1").arg(app.name));
    return ok;
}

void Apps::setDefault(const QString &id, const QString &mime)
{
    const QString file = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/mimeapps.list");
    QStringList lines;
    {
        QFile f(file);
        if (f.open(QIODevice::ReadOnly))
            lines = QString::fromUtf8(f.readAll()).split(u'\n');
    }
    while (!lines.isEmpty() && lines.last().trimmed().isEmpty())
        lines.removeLast();

    int section = lines.indexOf(QStringLiteral("[Default Applications]"));
    if (section < 0) {
        if (!lines.isEmpty())
            lines << QString();
        lines << QStringLiteral("[Default Applications]");
        section = int(lines.size()) - 1;
    }
    int end = section + 1;
    bool replaced = false;
    for (; end < lines.size() && !lines.at(end).startsWith(u'['); ++end) {
        if (lines.at(end).startsWith(mime + u'=')) {
            lines[end] = mime + u'=' + id + u';';
            replaced = true;
        }
    }
    if (!replaced)
        lines.insert(end, mime + u'=' + id + u';');

    QFile f(file);
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate))
        f.write((lines.join(u'\n') + u'\n').toUtf8());
}

AppIconProvider::AppIconProvider()
    : QQuickImageProvider(QQuickImageProvider::Pixmap)
{
}

QPixmap AppIconProvider::requestPixmap(const QString &id, QSize *size, const QSize &requestedSize)
{
    const int px = requestedSize.isValid() ? qMax(requestedSize.width(), requestedSize.height()) : 32;
    const QString name = QUrl::fromPercentEncoding(id.toUtf8());
    // a few apps name their icon with an extension or a path
    QString n = name;
    if (!n.startsWith(u'/'))
        n.remove(QRegularExpression(QStringLiteral("\\.(png|svg|xpm)$")));
    const QIcon icon = n.startsWith(u'/') ? QIcon(n) : QIcon::fromTheme(n);
    // nothing found: an empty result, and the UI shows a Material symbol instead
    const QPixmap pm = icon.isNull() ? QPixmap() : icon.pixmap(px, px);
    if (size)
        *size = pm.size();
    return pm;
}
