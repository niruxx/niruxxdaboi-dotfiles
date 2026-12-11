#include "foldermodel.h"
#include "thumbnails.h"

#include <QCollator>
#include <QDir>
#include <QDirIterator>
#include <QFileInfo>
#include <QMimeDatabase>
#include <QStandardPaths>
#include <QtConcurrent>

namespace {

constexpr int kSearchLimit = 5000;

QString trashFilesDir()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/Trash/files");
}

} // namespace

// A coarse category for a MIME type: picks the icon and its color in the UI.
QString fileKindFor(const QMimeType &mt)
{
    const QString n = mt.name();
    auto is = [&](const char *s) { return mt.inherits(QLatin1String(s)) || n == QLatin1String(s); };
    if (n.startsWith(u"image/"))
        return QStringLiteral("image");
    if (n.startsWith(u"video/"))
        return QStringLiteral("video");
    if (n.startsWith(u"audio/"))
        return QStringLiteral("audio");
    if (n.startsWith(u"font/") || n.contains(u"font"))
        return QStringLiteral("font");
    if (is("application/pdf") || is("application/postscript") || is("application/epub+zip"))
        return QStringLiteral("pdf");
    if (n.contains(u"spreadsheet") || n.contains(u"excel") || is("text/csv"))
        return QStringLiteral("spreadsheet");
    if (n.contains(u"presentation") || n.contains(u"powerpoint"))
        return QStringLiteral("presentation");
    if (n.contains(u"wordprocessing") || n.contains(u"msword") || n.contains(u"opendocument.text") || is("application/rtf"))
        return QStringLiteral("document");
    if (is("application/x-cd-image") || is("application/x-raw-disk-image") || n.contains(u"iso9660"))
        return QStringLiteral("disk");
    if (is("application/zip") || is("application/x-tar") || is("application/x-compressed-tar") || is("application/x-7z-compressed")
        || is("application/vnd.rar") || is("application/x-rar") || is("application/gzip") || is("application/x-xz")
        || is("application/zstd") || is("application/x-bzip2") || n.contains(u"archive") || n.contains(u"-package"))
        return QStringLiteral("archive");
    if (is("application/x-executable") || is("application/x-sharedlib") || is("application/x-pie-executable")
        || is("application/vnd.appimage") || is("application/x-desktop") || is("application/vnd.flatpak.ref"))
        return QStringLiteral("app");
    if (is("application/x-shellscript") || is("text/x-python") || n.startsWith(u"text/x-") || is("application/json")
        || is("application/xml") || is("text/html") || is("text/css") || is("application/javascript") || is("text/javascript")
        || is("text/markdown") || is("application/x-yaml") || is("application/toml") || n.contains(u"source"))
        return QStringLiteral("code");
    if (is("text/plain"))
        return QStringLiteral("text");
    return QStringLiteral("file");
}

namespace {

FileEntry makeEntry(const QFileInfo &fi, const QMimeDatabase &db)
{
    FileEntry e;
    e.name = fi.fileName();
    e.path = fi.absoluteFilePath();
    e.isLink = fi.isSymLink();
    e.isDir = fi.isDir();
    e.hidden = e.name.startsWith(u'.');
    e.modified = fi.lastModified();
    if (e.isDir) {
        e.mime = QStringLiteral("inode/directory");
        e.typeName = QObject::tr("Folder");
        e.kind = QStringLiteral("folder");
        // counting is cheap for a normal folder and tells more than a size
        QDir d(e.path);
        e.childCount = fi.isReadable() ? int(d.entryList(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden | QDir::System).size()) : -1;
    } else {
        // by name only: reading every file's contents would be slow on big folders
        const QMimeType mt = db.mimeTypeForFile(fi, QMimeDatabase::MatchExtension);
        e.mime = mt.name();
        e.typeName = mt.comment();
        e.kind = fileKindFor(mt);
        e.size = fi.size();
    }
    return e;
}

QList<FileEntry> listFolder(const QString &path, QString *error)
{
    QList<FileEntry> out;
    QDir dir(path);
    if (!dir.exists()) {
        *error = QObject::tr("This folder doesn't exist");
        return out;
    }
    if (!QFileInfo(path).isReadable()) {
        *error = QObject::tr("You don't have permission to see this folder");
        return out;
    }
    const QMimeDatabase db;
    const auto infos = dir.entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden | QDir::System, QDir::Unsorted);
    out.reserve(infos.size());
    for (const QFileInfo &fi : infos)
        out.append(makeEntry(fi, db));
    return out;
}

QList<FileEntry> searchTree(const QString &root, const QString &needle, bool hidden, const quint64 gen, const std::atomic<quint64> *current)
{
    QList<FileEntry> out;
    const QMimeDatabase db;
    QDir::Filters f = QDir::AllEntries | QDir::NoDotAndDotDot | QDir::System;
    if (hidden)
        f |= QDir::Hidden;
    QDirIterator it(root, f, QDirIterator::Subdirectories);
    while (it.hasNext() && out.size() < kSearchLimit) {
        if (current->load() != gen)
            return {};
        it.next();
        const QFileInfo fi = it.fileInfo();
        if (fi.fileName().contains(needle, Qt::CaseInsensitive))
            out.append(makeEntry(fi, db));
    }
    return out;
}

std::atomic<quint64> g_searchGen{0};

} // namespace

FolderModel::FolderModel(QObject *parent)
    : QAbstractListModel(parent)
{
    m_refresh.setSingleShot(true);
    m_refresh.setInterval(250);
    connect(&m_refresh, &QTimer::timeout, this, [this] {
        if (!searching())
            startLoad(false);
    });
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, &m_refresh, qOverload<>(&QTimer::start));

    m_searchDelay.setSingleShot(true);
    m_searchDelay.setInterval(300);
    connect(&m_searchDelay, &QTimer::timeout, this, [this] { startLoad(false); });
}

int FolderModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : int(m_items.size());
}

QHash<int, QByteArray> FolderModel::roleNames() const
{
    return {
        {NameRole, "name"},
        {PathRole, "path"},
        {IsDirRole, "isDir"},
        {IsLinkRole, "isLink"},
        {HiddenRole, "isHidden"},
        {SizeRole, "size"},
        {ModifiedRole, "modified"},
        {MimeRole, "mimeType"},
        {TypeNameRole, "typeName"},
        {KindRole, "kind"},
        {ChildCountRole, "childCount"},
        {SelectedRole, "selected"},
        {ThumbableRole, "thumbable"},
        {ParentRole, "parentPath"},
    };
}

QVariant FolderModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_items.size())
        return {};
    const FileEntry &e = m_items.at(index.row());
    switch (role) {
    case NameRole:
    case Qt::DisplayRole:
        return e.name;
    case PathRole:
        return e.path;
    case IsDirRole:
        return e.isDir;
    case IsLinkRole:
        return e.isLink;
    case HiddenRole:
        return e.hidden;
    case SizeRole:
        return double(e.size);
    case ModifiedRole:
        return e.modified;
    case MimeRole:
        return e.mime;
    case TypeNameRole:
        return e.typeName;
    case KindRole:
        return e.kind;
    case ChildCountRole:
        return e.childCount;
    case SelectedRole:
        return m_selected.contains(e.path);
    case ThumbableRole:
        return Thumbnails::canThumbnail(e.mime);
    case ParentRole:
        return QFileInfo(e.path).absolutePath();
    }
    return {};
}

void FolderModel::setPath(const QString &path)
{
    QString p = QDir::cleanPath(path);
    if (p.isEmpty())
        p = QDir::homePath();
    if (p == m_path)
        return;
    if (!m_watcher.directories().isEmpty())
        m_watcher.removePaths(m_watcher.directories());
    m_path = p;
    m_selected.clear();
    m_anchor.clear();
    emit pathChanged();
    emit selectionChanged();
    if (QFileInfo::exists(p))
        m_watcher.addPath(p);
    startLoad(true);
}

void FolderModel::setShowHidden(bool v)
{
    if (v == m_showHidden)
        return;
    m_showHidden = v;
    emit showHiddenChanged();
    if (searching())
        startLoad(false);
    else
        refilter();
}

void FolderModel::setSortKey(const QString &key)
{
    if (key == m_sortKey)
        return;
    m_sortKey = key;
    emit sortChanged();
    refilter();
}

void FolderModel::setSortDescending(bool v)
{
    if (v == m_sortDescending)
        return;
    m_sortDescending = v;
    emit sortChanged();
    refilter();
}

void FolderModel::setFoldersFirst(bool v)
{
    if (v == m_foldersFirst)
        return;
    m_foldersFirst = v;
    emit sortChanged();
    refilter();
}

void FolderModel::setFilter(const QString &f)
{
    if (f == m_filter)
        return;
    const bool wasSearching = searching();
    m_filter = f;
    emit filterChanged();
    if (searching())
        m_searchDelay.start();
    else if (wasSearching)
        startLoad(false);
    else
        refilter();
}

void FolderModel::setRecursive(bool v)
{
    if (v == m_recursive)
        return;
    const bool wasSearching = searching();
    m_recursive = v;
    emit filterChanged();
    if (searching() || wasSearching)
        startLoad(false);
}

bool FolderModel::isTrash() const
{
    return m_path == trashFilesDir();
}

bool FolderModel::writable() const
{
    return QFileInfo(m_path).isWritable() && !isTrash();
}

qint64 FolderModel::selectionSize() const
{
    qint64 total = 0;
    for (const FileEntry &e : m_items)
        if (!e.isDir && m_selected.contains(e.path))
            total += e.size;
    return total;
}

void FolderModel::reload()
{
    startLoad(false);
}

void FolderModel::setLoading(bool v)
{
    if (v != m_loading) {
        m_loading = v;
        emit loadingChanged();
    }
}

void FolderModel::setError(const QString &e)
{
    if (e != m_error) {
        m_error = e;
        emit errorChanged();
    }
}

void FolderModel::startLoad(bool fresh)
{
    const quint64 gen = ++m_generation;
    setLoading(true);
    const QString path = m_path;

    if (searching()) {
        const quint64 sgen = ++g_searchGen;
        const QString needle = m_filter;
        const bool hidden = m_showHidden;
        auto *w = new QFutureWatcher<QList<FileEntry>>(this);
        connect(w, &QFutureWatcherBase::finished, this, [this, w, gen] {
            w->deleteLater();
            if (gen != m_generation)
                return;
            setError({});
            applyLoaded(w->result(), true);
        });
        w->setFuture(QtConcurrent::run([path, needle, hidden, sgen] { return searchTree(path, needle, hidden, sgen, &g_searchGen); }));
        return;
    }

    auto *w = new QFutureWatcher<QPair<QList<FileEntry>, QString>>(this);
    connect(w, &QFutureWatcherBase::finished, this, [this, w, gen, fresh] {
        w->deleteLater();
        if (gen != m_generation)
            return;
        const auto [entries, err] = w->result();
        setError(err);
        applyLoaded(entries, fresh);
    });
    w->setFuture(QtConcurrent::run([path] {
        QString err;
        auto list = listFolder(path, &err);
        return qMakePair(list, err);
    }));
}

void FolderModel::applyLoaded(QList<FileEntry> entries, bool fresh)
{
    m_all = std::move(entries);
    if (fresh) {
        // a different folder: start over rather than diffing against the old one
        QList<FileEntry> items;
        for (const FileEntry &e : std::as_const(m_all))
            if (accepts(e))
                items.append(e);
        sortEntries(items);
        beginResetModel();
        m_items = std::move(items);
        endResetModel();
        emit countChanged();
    } else {
        refilter();
    }
    // selected files that are gone are no longer selected
    QSet<QString> present;
    for (const FileEntry &e : std::as_const(m_items))
        present.insert(e.path);
    if (!(m_selected - present).isEmpty()) {
        m_selected &= present;
        emit selectionChanged();
    }
    setLoading(false);
    if (fresh)
        emit loaded();
}

bool FolderModel::accepts(const FileEntry &e) const
{
    if (!m_showHidden && e.hidden)
        return false;
    if (!m_filter.isEmpty() && !searching() && !e.name.contains(m_filter, Qt::CaseInsensitive))
        return false;
    return true;
}

void FolderModel::sortEntries(QList<FileEntry> &list) const
{
    QCollator coll;
    coll.setNumericMode(true);
    coll.setCaseSensitivity(Qt::CaseInsensitive);
    const QString key = m_sortKey;
    const bool desc = m_sortDescending;
    const bool dirsFirst = m_foldersFirst;
    std::stable_sort(list.begin(), list.end(), [&](const FileEntry &a, const FileEntry &b) {
        if (dirsFirst && a.isDir != b.isDir)
            return a.isDir;
        int c = 0;
        if (key == QLatin1String("size")) {
            const qint64 sa = a.isDir ? a.childCount : a.size;
            const qint64 sb = b.isDir ? b.childCount : b.size;
            c = sa < sb ? -1 : sa > sb ? 1 : 0;
        } else if (key == QLatin1String("modified")) {
            c = a.modified < b.modified ? -1 : a.modified > b.modified ? 1 : 0;
        } else if (key == QLatin1String("type")) {
            c = coll.compare(a.typeName, b.typeName);
        }
        if (c == 0)
            c = coll.compare(a.name, b.name);
        if (c == 0)
            c = QString::compare(a.path, b.path);
        return desc ? c > 0 : c < 0;
    });
}

void FolderModel::refilter()
{
    QList<FileEntry> items;
    for (const FileEntry &e : std::as_const(m_all))
        if (accepts(e))
            items.append(e);
    sortEntries(items);
    setItems(std::move(items));
}

// Moves the shown list to `next` with row inserts/removes/changes instead of a
// reset, so views keep their scroll position and animate what changed.
void FolderModel::setItems(QList<FileEntry> next)
{
    QHash<QString, int> wanted;
    for (int i = 0; i < next.size(); ++i)
        wanted.insert(next.at(i).path, i);

    // 1. drop rows that are gone
    for (int i = int(m_items.size()) - 1; i >= 0; --i) {
        if (!wanted.contains(m_items.at(i).path)) {
            beginRemoveRows({}, i, i);
            m_items.removeAt(i);
            endRemoveRows();
        }
    }

    // 2. what's left must already be in the new order; if sorting changed, move rows
    for (int i = 0; i < next.size(); ++i) {
        const FileEntry &want = next.at(i);
        if (i < m_items.size() && m_items.at(i).path == want.path) {
            if (!m_items.at(i).sameAs(want)) {
                m_items[i] = want;
                emit dataChanged(index(i), index(i));
            }
            continue;
        }
        int found = -1;
        for (int j = i + 1; j < m_items.size(); ++j) {
            if (m_items.at(j).path == want.path) {
                found = j;
                break;
            }
        }
        if (found >= 0) {
            beginMoveRows({}, found, found, {}, i);
            m_items.move(found, i);
            endMoveRows();
            if (!m_items.at(i).sameAs(want)) {
                m_items[i] = want;
                emit dataChanged(index(i), index(i));
            }
        } else {
            beginInsertRows({}, i, i);
            m_items.insert(i, want);
            endInsertRows();
        }
    }
    if (m_items.size() > next.size()) {
        beginRemoveRows({}, int(next.size()), int(m_items.size()) - 1);
        m_items.resize(next.size());
        endRemoveRows();
    }
    emit countChanged();
}

QVariantMap FolderModel::get(int row) const
{
    QVariantMap m;
    if (row < 0 || row >= m_items.size())
        return m;
    const auto roles = roleNames();
    for (auto it = roles.cbegin(); it != roles.cend(); ++it)
        m.insert(QString::fromUtf8(it.value()), data(index(row), it.key()));
    return m;
}

int FolderModel::indexOf(const QString &path) const
{
    for (int i = 0; i < m_items.size(); ++i)
        if (m_items.at(i).path == path)
            return i;
    return -1;
}

// type-ahead: the next item (wrapping, starting at `from`) whose name starts with `prefix`
int FolderModel::indexOfPrefix(const QString &prefix, int from) const
{
    const int n = int(m_items.size());
    for (int k = 0; k < n; ++k) {
        const int i = (qMax(0, from) + k) % n;
        if (m_items.at(i).name.startsWith(prefix, Qt::CaseInsensitive))
            return i;
    }
    return -1;
}

void FolderModel::emitSelectionRows(const QSet<QString> &before)
{
    for (int i = 0; i < m_items.size(); ++i) {
        const QString &p = m_items.at(i).path;
        if (before.contains(p) != m_selected.contains(p))
            emit dataChanged(index(i), index(i), {SelectedRole});
    }
    emit selectionChanged();
}

void FolderModel::select(int row, const QString &mode)
{
    if (row < 0 || row >= m_items.size())
        return;
    const QSet<QString> before = m_selected;
    const QString path = m_items.at(row).path;
    if (mode == QLatin1String("toggle")) {
        if (!m_selected.remove(path))
            m_selected.insert(path);
        m_anchor = path;
    } else if (mode == QLatin1String("range")) {
        const int a = qMax(0, indexOf(m_anchor));
        m_selected.clear();
        for (int i = qMin(a, row); i <= qMax(a, row); ++i)
            m_selected.insert(m_items.at(i).path);
    } else if (mode == QLatin1String("add")) {
        m_selected.insert(path);
        m_anchor = path;
    } else {
        m_selected = {path};
        m_anchor = path;
    }
    emitSelectionRows(before);
}

void FolderModel::selectRows(const QList<int> &rows, bool add)
{
    const QSet<QString> before = m_selected;
    if (!add)
        m_selected.clear();
    for (int r : rows)
        if (r >= 0 && r < m_items.size())
            m_selected.insert(m_items.at(r).path);
    if (before != m_selected)
        emitSelectionRows(before);
}

void FolderModel::selectPaths(const QStringList &paths)
{
    const QSet<QString> before = m_selected;
    m_selected = QSet<QString>(paths.cbegin(), paths.cend());
    if (!paths.isEmpty())
        m_anchor = paths.last();
    emitSelectionRows(before);
}

void FolderModel::selectAll()
{
    const QSet<QString> before = m_selected;
    for (const FileEntry &e : std::as_const(m_items))
        m_selected.insert(e.path);
    emitSelectionRows(before);
}

void FolderModel::invertSelection()
{
    const QSet<QString> before = m_selected;
    m_selected.clear();
    for (const FileEntry &e : std::as_const(m_items))
        if (!before.contains(e.path))
            m_selected.insert(e.path);
    emitSelectionRows(before);
}

void FolderModel::clearSelection()
{
    if (m_selected.isEmpty())
        return;
    const QSet<QString> before = m_selected;
    m_selected.clear();
    emitSelectionRows(before);
}

bool FolderModel::isSelected(int row) const
{
    return row >= 0 && row < m_items.size() && m_selected.contains(m_items.at(row).path);
}

QStringList FolderModel::selectedPaths() const
{
    QStringList out;
    for (const FileEntry &e : m_items)
        if (m_selected.contains(e.path))
            out.append(e.path);
    return out;
}
