#include "fileops.h"
#include "foldermodel.h"

#include <QClipboard>
#include <QCoreApplication>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QDirIterator>
#include <QElapsedTimer>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QLocale>
#include <QMimeData>
#include <QMimeDatabase>
#include <QPointer>
#include <QProcess>
#include <QSettings>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QTimer>
#include <QUrl>
#include <QRegularExpression>
#include <QThreadPool>

namespace {

QString trashRoot()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/Trash");
}

// "name (2).ext", keeping double extensions like .tar.gz together
QString uniqueIn(const QString &dir, const QString &name)
{
    if (!QFileInfo::exists(dir + u'/' + name) && !QFileInfo(dir + u'/' + name).isSymLink())
        return name;
    QString base = name;
    QString ext;
    static const QRegularExpression re(QStringLiteral("^(.+?)((\\.tar)?\\.[A-Za-z0-9]{1,5})$"));
    const auto m = re.match(name);
    if (m.hasMatch() && !name.startsWith(u'.')) {
        base = m.captured(1);
        ext = m.captured(2);
    }
    // "name (3)" continues from 3, rather than becoming "name (3) (2)"
    static const QRegularExpression num(QStringLiteral("^(.*) \\((\\d+)\\)$"));
    int n = 2;
    const auto nm = num.match(base);
    if (nm.hasMatch()) {
        base = nm.captured(1);
        n = nm.captured(2).toInt() + 1;
    }
    for (;; ++n) {
        const QString candidate = QStringLiteral("%1 (%2)%3").arg(base).arg(n).arg(ext);
        if (!QFileInfo::exists(dir + u'/' + candidate))
            return candidate;
    }
}

qint64 treeSize(const QString &path, int *files = nullptr, int *folders = nullptr)
{
    const QFileInfo fi(path);
    if (fi.isSymLink())
        return 0;
    if (!fi.isDir()) {
        if (files)
            ++*files;
        return fi.size();
    }
    qint64 total = 0;
    QDirIterator it(path, QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden | QDir::System, QDirIterator::Subdirectories);
    while (it.hasNext()) {
        it.next();
        const QFileInfo f = it.fileInfo();
        if (f.isSymLink())
            continue;
        if (f.isDir()) {
            if (folders)
                ++*folders;
        } else {
            total += f.size();
            if (files)
                ++*files;
        }
    }
    return total;
}

struct CopyState
{
    qint64 done = 0;
    qint64 total = 0;
    std::function<void(qint64, const QString &)> progress;
    std::shared_ptr<std::atomic<bool>> cancel;
};

QString copyTree(const QString &from, const QString &to, CopyState &st)
{
    if (st.cancel->load())
        return QObject::tr("Cancelled");
    const QFileInfo fi(from);
    if (fi.isSymLink()) {
        if (!QFile::link(fi.symLinkTarget(), to))
            return QObject::tr("Couldn't copy the link %1").arg(fi.fileName());
        return {};
    }
    if (fi.isDir()) {
        if (!QDir().mkpath(to))
            return QObject::tr("Couldn't create %1").arg(to);
        const auto entries = QDir(from).entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden | QDir::System);
        for (const QFileInfo &e : entries) {
            const QString err = copyTree(e.absoluteFilePath(), to + u'/' + e.fileName(), st);
            if (!err.isEmpty())
                return err;
        }
        QFile::setPermissions(to, fi.permissions());
        return {};
    }

    QFile in(from);
    QFile out(to);
    if (!in.open(QIODevice::ReadOnly))
        return QObject::tr("Couldn't read %1").arg(fi.fileName());
    if (!out.open(QIODevice::WriteOnly | QIODevice::Truncate))
        return QObject::tr("Couldn't write %1").arg(to);
    st.progress(st.done, fi.fileName());
    QByteArray buf(1 << 20, Qt::Uninitialized);
    while (!in.atEnd()) {
        if (st.cancel->load()) {
            out.close();
            out.remove();
            return QObject::tr("Cancelled");
        }
        const qint64 n = in.read(buf.data(), buf.size());
        if (n < 0 || out.write(buf.constData(), n) != n) {
            out.close();
            out.remove();
            return QObject::tr("Couldn't copy %1 (is the drive full?)").arg(fi.fileName());
        }
        st.done += n;
        st.progress(st.done, fi.fileName());
    }
    out.flush();
    out.setFileTime(fi.lastModified(), QFileDevice::FileModificationTime);
    out.close();
    QFile::setPermissions(to, fi.permissions());
    return {};
}

bool removeTree(const QString &path)
{
    const QFileInfo fi(path);
    if (fi.isDir() && !fi.isSymLink())
        return QDir(path).removeRecursively();
    return QFile::remove(path);
}

QString infoFileFor(const QString &trashedPath)
{
    const QFileInfo fi(trashedPath);
    return QFileInfo(fi.absolutePath()).absolutePath() + QStringLiteral("/info/") + fi.fileName() + QStringLiteral(".trashinfo");
}

QString plural(int n, const QString &one, const QString &many)
{
    return n == 1 ? one : many.arg(n);
}

} // namespace

FileOps::FileOps(QObject *parent)
    : QObject(parent)
{
    connect(QGuiApplication::clipboard(), &QClipboard::dataChanged, this, &FileOps::clipboardChanged);
    QDir().mkpath(trashRoot() + QStringLiteral("/files"));
    QDir().mkpath(trashRoot() + QStringLiteral("/info"));
    m_trashWatcher.addPath(trashRoot() + QStringLiteral("/files"));
    connect(&m_trashWatcher, &QFileSystemWatcher::directoryChanged, this, &FileOps::trashChanged);
}

QString FileOps::homePath() const
{
    return QDir::homePath();
}

QString FileOps::trashPath() const
{
    return trashRoot() + QStringLiteral("/files");
}

bool FileOps::trashEmpty() const
{
    return QDir(trashPath()).isEmpty(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden | QDir::System);
}

// ── Jobs ──

QVariantList FileOps::jobs() const
{
    QVariantList out;
    for (const Job &j : m_jobs)
        out.append(QVariantMap{{"id", j.id}, {"title", j.title}, {"detail", j.detail}, {"icon", j.icon},
                               {"progress", j.progress}, {"done", j.done}, {"error", j.error}});
    return out;
}

int FileOps::startJob(const QString &title, const QString &icon)
{
    Job j;
    j.id = m_nextId++;
    j.title = title;
    j.icon = icon;
    m_jobs.append(j);
    emit jobsChanged();
    return j.id;
}

void FileOps::updateJob(int id, double progress, const QString &detail)
{
    for (Job &j : m_jobs) {
        if (j.id == id) {
            j.progress = progress;
            j.detail = detail;
            emit jobsChanged();
            return;
        }
    }
}

void FileOps::finishJob(int id, const QString &error, const QString &doneMessage)
{
    for (Job &j : m_jobs) {
        if (j.id != id)
            continue;
        const bool cancelled = j.cancel->load();
        j.done = true;
        j.progress = 1;
        j.error = cancelled ? QString() : error;
        emit jobsChanged();
        if (!j.error.isEmpty()) {
            emit failed(j.error);
        } else {
            if (!doneMessage.isEmpty() && !cancelled)
                emit notify(doneMessage, {});
            QTimer::singleShot(cancelled ? 0 : 1800, this, [this, id] { dismissJob(id); });
        }
        return;
    }
}

void FileOps::cancelJob(int id)
{
    for (Job &j : m_jobs)
        if (j.id == id)
            j.cancel->store(true);
}

void FileOps::dismissJob(int id)
{
    for (int i = 0; i < m_jobs.size(); ++i) {
        if (m_jobs.at(i).id == id) {
            m_jobs.removeAt(i);
            emit jobsChanged();
            return;
        }
    }
}

void FileOps::copy(const QStringList &sources, const QString &destDir)
{
    transfer(sources, destDir, false);
}

void FileOps::move(const QStringList &sources, const QString &destDir)
{
    transfer(sources, destDir, true);
}

void FileOps::drop(const QStringList &sources, const QString &destDir, bool copy)
{
    if (sources.isEmpty())
        return;
    const QString destRoot = QStorageInfo(destDir).rootPath();
    QStringList moves, copies;
    for (const QString &s : sources) {
        if (copy || QStorageInfo(s).rootPath() != destRoot)
            copies << s;
        else if (QFileInfo(s).absolutePath() != QDir::cleanPath(destDir))
            moves << s;
    }
    if (!moves.isEmpty())
        transfer(moves, destDir, true);
    if (!copies.isEmpty())
        transfer(copies, destDir, false);
}

void FileOps::transfer(const QStringList &sources, const QString &destDirIn, bool move)
{
    const QString destDir = QDir::cleanPath(destDirIn);
    if (sources.isEmpty())
        return;
    if (!QFileInfo(destDir).isWritable()) {
        emit failed(tr("You can't add files to %1").arg(QFileInfo(destDir).fileName()));
        return;
    }

    const int n = int(sources.size());
    const QString what = n == 1 ? QFileInfo(sources.first()).fileName() : tr("%1 items").arg(n);
    const int id = startJob(move ? tr("Moving %1").arg(what) : tr("Copying %1").arg(what), move ? QStringLiteral("drive_file_move") : QStringLiteral("file_copy"));
    auto cancel = m_jobs.last().cancel;
    QPointer<FileOps> self(this);

    QThreadPool::globalInstance()->start([=] {
        QStringList errors;
        QList<QPair<QString, QString>> slow;
        QList<QPair<QString, QString>> moved; // for undo

        for (const QString &src : sources) {
            const QFileInfo fi(src);
            if (!fi.exists() && !fi.isSymLink())
                continue;
            const QString from = fi.absoluteFilePath();
            if (move && fi.absolutePath() == destDir)
                continue;
            if (fi.isDir() && (destDir == from || destDir.startsWith(from + u'/'))) {
                errors << tr("Can't put %1 inside itself").arg(fi.fileName());
                continue;
            }
            const QString to = destDir + u'/' + uniqueIn(destDir, fi.fileName());
            // same drive: a rename, instant at any size
            if (move && QDir().rename(from, to)) {
                moved.append({from, to});
                continue;
            }
            slow.append({from, to});
        }

        CopyState st;
        st.cancel = cancel;
        for (const auto &op : slow)
            st.total += treeSize(op.first);
        QElapsedTimer tick;
        tick.start();
        st.progress = [&](qint64 done, const QString &name) {
            if (tick.elapsed() < 80)
                return;
            tick.restart();
            const double p = st.total > 0 ? double(done) / st.total : -1;
            const QString detail = QStringLiteral("%1 · %2 of %3").arg(name, QLocale().formattedDataSize(done), QLocale().formattedDataSize(st.total));
            QMetaObject::invokeMethod(self, [self, id, p, detail] { if (self) self->updateJob(id, p, detail); }, Qt::QueuedConnection);
        };

        for (const auto &[from, to] : slow) {
            const QString err = copyTree(from, to, st);
            if (!err.isEmpty()) {
                // don't leave half a folder behind
                if (QFileInfo::exists(to))
                    removeTree(to);
                if (!cancel->load())
                    errors << err;
                break;
            }
            if (move) {
                if (removeTree(from))
                    moved.append({from, to});
                else
                    errors << tr("Copied %1, but couldn't remove the original").arg(QFileInfo(from).fileName());
            }
        }

        QMetaObject::invokeMethod(self, [=] {
            if (!self)
                return;
            if (move && !moved.isEmpty()) {
                self->setUndo(tr("Undo move"), [self, moved] {
                    for (const auto &[from, to] : moved)
                        if (!QDir().rename(to, from))
                            self->transfer({to}, QFileInfo(from).absolutePath(), true);
                });
            }
            self->finishJob(id, errors.join(u'\n'), {});
        }, Qt::QueuedConnection);
    });
}

void FileOps::trash(const QStringList &paths)
{
    QList<QPair<QString, QString>> done;
    QStringList failedNames;
    for (const QString &p : paths) {
        QString inTrash;
        if (QFile::moveToTrash(p, &inTrash))
            done.append({p, inTrash});
        else
            failedNames << QFileInfo(p).fileName();
    }
    if (!failedNames.isEmpty())
        emit failed(tr("Couldn't move %1 to the Trash. Delete permanently with Shift+Delete instead.").arg(failedNames.join(QStringLiteral(", "))));
    if (done.isEmpty())
        return;
    setUndo(tr("Undo"), [this, done] {
        for (const auto &[orig, inTrash] : done) {
            if (QDir().rename(inTrash, orig))
                QFile::remove(infoFileFor(inTrash));
        }
        emit trashChanged();
    });
    emit trashChanged();
    emit notify(done.size() == 1 ? tr("Moved “%1” to the Trash").arg(QFileInfo(done.first().first).fileName())
                                 : tr("Moved %1 items to the Trash").arg(done.size()),
                tr("Undo"));
}

void FileOps::deletePermanently(const QStringList &paths)
{
    if (paths.isEmpty())
        return;
    const int id = startJob(plural(int(paths.size()), tr("Deleting 1 item"), tr("Deleting %1 items")), QStringLiteral("delete_forever"));
    QPointer<FileOps> self(this);
    QThreadPool::globalInstance()->start([=] {
        QStringList errors;
        for (const QString &p : paths) {
            const bool inTrash = p.startsWith(trashRoot() + QStringLiteral("/files/"));
            if (!removeTree(p))
                errors << tr("Couldn't delete %1").arg(QFileInfo(p).fileName());
            else if (inTrash)
                QFile::remove(infoFileFor(p));
        }
        QMetaObject::invokeMethod(self, [=] {
            if (!self)
                return;
            emit self->trashChanged();
            self->finishJob(id, errors.join(u'\n'), errors.isEmpty() ? plural(int(paths.size()), tr("Deleted 1 item"), tr("Deleted %1 items")) : QString());
        }, Qt::QueuedConnection);
    });
}

QString FileOps::trashOrigin(const QString &trashedPath) const
{
    QSettings info(infoFileFor(trashedPath), QSettings::IniFormat);
    const QString raw = info.value(QStringLiteral("Trash Info/Path")).toString();
    if (raw.isEmpty())
        return {};
    // the spec stores it percent-encoded, relative to the trash's drive for drive trashes
    QString path = QUrl::fromPercentEncoding(raw.toUtf8());
    if (!path.startsWith(u'/')) {
        const QString top = QFileInfo(QFileInfo(trashedPath).absolutePath()).absolutePath();
        path = QFileInfo(top).absolutePath() + u'/' + path;
    }
    return path;
}

void FileOps::restore(const QStringList &trashedPaths)
{
    QStringList errors;
    int restored = 0;
    for (const QString &t : trashedPaths) {
        QString dest = trashOrigin(t);
        if (dest.isEmpty()) {
            errors << tr("Don't know where %1 came from").arg(QFileInfo(t).fileName());
            continue;
        }
        const QFileInfo di(dest);
        QDir().mkpath(di.absolutePath());
        dest = di.absolutePath() + u'/' + uniqueIn(di.absolutePath(), di.fileName());
        if (QDir().rename(t, dest)) {
            QFile::remove(infoFileFor(t));
            ++restored;
        } else {
            // the original folder is on another drive
            transfer({t}, di.absolutePath(), true);
            QFile::remove(infoFileFor(t));
            ++restored;
        }
    }
    if (!errors.isEmpty())
        emit failed(errors.join(u'\n'));
    if (restored)
        emit notify(plural(restored, tr("Restored 1 item"), tr("Restored %1 items")), {});
    emit trashChanged();
}

void FileOps::emptyTrash()
{
    const int id = startJob(tr("Emptying the Trash"), QStringLiteral("delete_sweep"));
    QPointer<FileOps> self(this);
    QThreadPool::globalInstance()->start([=] {
        bool ok = true;
        for (const QString &sub : {QStringLiteral("/files"), QStringLiteral("/info")}) {
            QDir d(trashRoot() + sub);
            const auto entries = d.entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden | QDir::System);
            for (const QFileInfo &e : entries)
                ok = removeTree(e.absoluteFilePath()) && ok;
        }
        QMetaObject::invokeMethod(self, [=] {
            if (!self)
                return;
            emit self->trashChanged();
            self->finishJob(id, ok ? QString() : tr("Some items couldn't be deleted"), ok ? tr("The Trash is empty") : QString());
        }, Qt::QueuedConnection);
    });
}

void FileOps::runProcessJob(const QString &title, const QString &icon, const QString &program, const QStringList &args, const QString &workDir, const QString &doneMessage)
{
    if (QStandardPaths::findExecutable(program).isEmpty()) {
        emit failed(tr("%1 isn't installed").arg(program));
        return;
    }
    const int id = startJob(title, icon);
    auto *p = new QProcess(this);
    p->setWorkingDirectory(workDir);
    auto cancel = m_jobs.last().cancel;
    auto *poll = new QTimer(p);
    connect(poll, &QTimer::timeout, p, [p, cancel] { if (cancel->load()) p->kill(); });
    poll->start(200);
    connect(p, &QProcess::finished, this, [=, this](int code, QProcess::ExitStatus status) {
        const QString err = QString::fromUtf8(p->readAllStandardError()).trimmed().split(u'\n').last();
        p->deleteLater();
        finishJob(id, (code == 0 && status == QProcess::NormalExit) ? QString() : (err.isEmpty() ? tr("%1 failed").arg(title) : err), doneMessage);
    });
    p->start(program, args);
}

bool FileOps::isArchive(const QString &path) const
{
    static const QStringList types{
        "application/zip", "application/x-tar", "application/x-compressed-tar", "application/x-bzip2-compressed-tar",
        "application/x-xz-compressed-tar", "application/x-zstd-compressed-tar", "application/x-7z-compressed",
        "application/vnd.rar", "application/x-rar", "application/gzip", "application/x-xz", "application/x-bzip2",
        "application/zstd", "application/x-cpio", "application/x-iso9660-image", "application/x-lzma-compressed-tar",
        "application/x-java-archive"};
    const QMimeType mt = QMimeDatabase().mimeTypeForFile(path, QMimeDatabase::MatchExtension);
    for (const QString &t : types)
        if (mt.inherits(t))
            return true;
    return false;
}

void FileOps::extract(const QStringList &archives, const QString &destDir)
{
    for (const QString &a : archives) {
        const QFileInfo fi(a);
        QString stem = fi.fileName();
        static const QRegularExpression ext(QStringLiteral("(\\.tar)?\\.[A-Za-z0-9]{1,5}$"));
        stem.remove(ext);
        const QString target = destDir + u'/' + uniqueIn(destDir, stem.isEmpty() ? fi.fileName() + QStringLiteral(" (contents)") : stem);
        QDir().mkpath(target);
        runProcessJob(tr("Extracting %1").arg(fi.fileName()), QStringLiteral("unarchive"), QStringLiteral("bsdtar"),
                      {"-xf", fi.absoluteFilePath(), "-C", target}, destDir, tr("Extracted %1").arg(fi.fileName()));
    }
}

void FileOps::compress(const QStringList &paths, const QString &archivePath)
{
    if (paths.isEmpty())
        return;
    const QString dir = QFileInfo(paths.first()).absolutePath();
    QStringList args{"-a", "-cf", archivePath, "--"};
    for (const QString &p : paths)
        args << QFileInfo(p).fileName();
    runProcessJob(tr("Compressing to %1").arg(QFileInfo(archivePath).fileName()), QStringLiteral("archive"), QStringLiteral("bsdtar"), args, dir,
                  tr("Created %1").arg(QFileInfo(archivePath).fileName()));
}

void FileOps::setUndo(const QString &label, std::function<void()> fn)
{
    m_undo = std::move(fn);
    m_undoLabel = label;
    emit undoChanged();
}

void FileOps::undo()
{
    if (!m_undo)
        return;
    auto fn = std::move(m_undo);
    m_undo = nullptr;
    m_undoLabel.clear();
    emit undoChanged();
    fn();
}

// ── Quick operations ──

QString FileOps::rename(const QString &path, const QString &newNameIn)
{
    const QString newName = newNameIn.trimmed();
    const QFileInfo fi(path);
    if (newName.isEmpty())
        return tr("The name can't be empty");
    if (newName.contains(u'/'))
        return tr("Names can't contain “/”");
    if (newName == u"." || newName == u"..")
        return tr("That name is reserved");
    if (newName == fi.fileName())
        return {};
    const QString to = fi.absolutePath() + u'/' + newName;
    // a case-only rename is the same file on some drives
    if (QFileInfo::exists(to) && newName.compare(fi.fileName(), Qt::CaseInsensitive) != 0)
        return tr("“%1” already exists").arg(newName);
    if (!QDir().rename(path, to))
        return tr("Couldn't rename “%1”").arg(fi.fileName());
    setUndo(tr("Undo rename"), [to, path] { QDir().rename(to, path); });
    return {};
}

QString FileOps::newFolder(const QString &dir, const QString &name)
{
    const QString n = name.trimmed();
    if (n.isEmpty() || n.contains(u'/'))
        return tr("That isn't a valid name");
    if (QFileInfo::exists(dir + u'/' + n))
        return tr("“%1” already exists").arg(n);
    if (!QDir(dir).mkdir(n))
        return tr("Couldn't create the folder");
    return {};
}

QString FileOps::newFile(const QString &dir, const QString &name)
{
    const QString n = name.trimmed();
    if (n.isEmpty() || n.contains(u'/'))
        return tr("That isn't a valid name");
    QFile f(dir + u'/' + n);
    if (f.exists())
        return tr("“%1” already exists").arg(n);
    if (!f.open(QIODevice::WriteOnly))
        return tr("Couldn't create the file");
    return {};
}

QString FileOps::makeLink(const QString &target, const QString &dir)
{
    const QFileInfo fi(target);
    const QString name = uniqueIn(dir, tr("Link to %1").arg(fi.fileName()));
    if (!QFile::link(fi.absoluteFilePath(), dir + u'/' + name))
        return tr("Couldn't create the link");
    return {};
}

QString FileOps::setExecutable(const QString &path, bool on)
{
    QFile::Permissions p = QFile::permissions(path);
    const QFile::Permissions x = QFile::ExeOwner | QFile::ExeUser | QFile::ExeGroup | QFile::ExeOther;
    p = on ? (p | x) : (p & ~x);
    return QFile::setPermissions(path, p) ? QString() : tr("Couldn't change permissions");
}

// ── Clipboard ──
// Written in the formats GTK (x-special/gnome-copied-files) and KDE
// (application/x-kde-cutselection) file managers read, so copy / paste works
// between them and Flamenco Files.

void FileOps::copyToClipboard(const QStringList &paths, bool cut)
{
    auto *mime = new QMimeData;
    QList<QUrl> urls;
    QByteArray gnome = cut ? "cut" : "copy";
    for (const QString &p : paths) {
        const QUrl u = QUrl::fromLocalFile(p);
        urls << u;
        gnome += '\n' + u.toEncoded();
    }
    mime->setUrls(urls);
    mime->setData(QStringLiteral("x-special/gnome-copied-files"), gnome);
    mime->setData(QStringLiteral("application/x-kde-cutselection"), cut ? "1" : "0");
    mime->setText(paths.join(u'\n'));
    QGuiApplication::clipboard()->setMimeData(mime);
    emit notify(cut ? plural(int(paths.size()), tr("Cut 1 item"), tr("Cut %1 items")) : plural(int(paths.size()), tr("Copied 1 item"), tr("Copied %1 items")), {});
}

void FileOps::copyText(const QString &text)
{
    QGuiApplication::clipboard()->setText(text);
    emit notify(tr("Copied to the clipboard"), {});
}

static QList<QUrl> clipboardUrls(bool *cut)
{
    const QMimeData *m = QGuiApplication::clipboard()->mimeData();
    if (cut)
        *cut = false;
    if (!m)
        return {};
    QList<QUrl> urls;
    const QByteArray gnome = m->data(QStringLiteral("x-special/gnome-copied-files"));
    if (!gnome.isEmpty()) {
        const auto lines = gnome.split('\n');
        if (cut)
            *cut = lines.value(0).trimmed() == "cut";
        for (int i = 1; i < lines.size(); ++i)
            if (!lines.at(i).trimmed().isEmpty())
                urls << QUrl::fromEncoded(lines.at(i).trimmed());
    } else {
        urls = m->urls();
        if (cut)
            *cut = m->data(QStringLiteral("application/x-kde-cutselection")) == "1";
    }
    QList<QUrl> local;
    for (const QUrl &u : urls)
        if (u.isLocalFile())
            local << u;
    return local;
}

bool FileOps::clipboardHasFiles() const
{
    return !clipboardUrls(nullptr).isEmpty();
}

bool FileOps::clipboardIsCut() const
{
    bool cut = false;
    clipboardUrls(&cut);
    return cut;
}

int FileOps::clipboardCount() const
{
    return int(clipboardUrls(nullptr).size());
}

void FileOps::paste(const QString &destDir)
{
    bool cut = false;
    const QList<QUrl> urls = clipboardUrls(&cut);
    QStringList paths;
    for (const QUrl &u : urls)
        paths << u.toLocalFile();
    if (paths.isEmpty())
        return;
    transfer(paths, destDir, cut);
    if (cut)
        QGuiApplication::clipboard()->clear();
}

// ── Other apps ──

void FileOps::open(const QString &path)
{
    if (!QDesktopServices::openUrl(QUrl::fromLocalFile(path)))
        emit failed(tr("No app is set to open “%1”").arg(QFileInfo(path).fileName()));
}

void FileOps::newWindow(const QString &path)
{
    QProcess::startDetached(QCoreApplication::applicationFilePath(), {path});
}

void FileOps::openTerminal(const QString &dir, const QString &terminal)
{
    QStringList cmd = QProcess::splitCommand(terminal.isEmpty() ? QStringLiteral("kitty") : terminal);
    const QString prog = cmd.takeFirst();
    const QString name = QFileInfo(prog).fileName();
    // most terminals start in their working directory; a few need to be told
    if (name == u"wezterm")
        cmd << "start" << "--cwd" << dir;
    else if (name == u"konsole")
        cmd << "--workdir" << dir;
    else if (name == u"gnome-terminal" || name == u"kgx" || name == u"ptyxis")
        cmd << ("--working-directory=" + dir);
    else if (name == u"alacritty")
        cmd << "--working-directory" << dir;
    if (!QProcess::startDetached(prog, cmd, dir))
        emit failed(tr("Couldn't start %1").arg(prog));
}

// ── Info ──

QString FileOps::uniqueName(const QString &dir, const QString &name) const
{
    return uniqueIn(dir, name);
}

QString FileOps::formatSize(double bytes) const
{
    return QLocale().formattedDataSize(qint64(bytes), 1);
}

bool FileOps::exists(const QString &path) const
{
    return QFileInfo::exists(path);
}

bool FileOps::isDir(const QString &path) const
{
    return QFileInfo(path).isDir();
}

QString FileOps::parentOf(const QString &path) const
{
    const QString clean = QDir::cleanPath(path);
    return clean == u"/" ? QString() : QFileInfo(clean).absolutePath();
}

QString FileOps::normalize(const QString &typed, const QString &base) const
{
    QString p = typed.trimmed();
    if (p.startsWith(QStringLiteral("file://")))
        p = QUrl(p).toLocalFile();
    if (p == u"~" || p.startsWith(QStringLiteral("~/")))
        p.replace(0, 1, QDir::homePath());
    if (p.startsWith(QStringLiteral("$HOME")))
        p.replace(0, 5, QDir::homePath());
    if (!p.startsWith(u'/'))
        p = base + u'/' + p;
    return QDir::cleanPath(p);
}

QStringList FileOps::urlsToPaths(const QVariant &urls) const
{
    QStringList out;
    for (const QVariant &v : urls.toList()) {
        const QUrl u = v.toUrl();
        if (u.isLocalFile())
            out << u.toLocalFile();
    }
    return out;
}

QVariantMap FileOps::info(const QString &path) const
{
    const QFileInfo fi(path);
    QVariantMap m;
    m["name"] = fi.fileName().isEmpty() ? path : fi.fileName();
    m["path"] = fi.absoluteFilePath();
    m["parent"] = fi.absolutePath();
    m["isDir"] = fi.isDir();
    m["isLink"] = fi.isSymLink();
    m["linkTarget"] = fi.isSymLink() ? fi.symLinkTarget() : QString();
    m["size"] = double(fi.size());
    m["modified"] = fi.lastModified();
    m["accessed"] = fi.lastRead();
    m["created"] = fi.birthTime();
    m["owner"] = fi.owner();
    m["group"] = fi.group();
    m["readable"] = fi.isReadable();
    m["writable"] = fi.isWritable();
    m["executable"] = fi.isExecutable() && !fi.isDir();
    const QMimeType mt = fi.isDir() ? QMimeDatabase().mimeTypeForName(QStringLiteral("inode/directory")) : QMimeDatabase().mimeTypeForFile(fi);
    m["mimeType"] = mt.name();
    m["typeName"] = mt.comment();

    const auto p = fi.permissions();
    auto bits = [&](QFile::Permission r, QFile::Permission w, QFile::Permission x) {
        return QString(p & r ? u'r' : u'-') + (p & w ? u'w' : u'-') + (p & x ? u'x' : u'-');
    };
    m["permissions"] = bits(QFile::ReadOwner, QFile::WriteOwner, QFile::ExeOwner) + bits(QFile::ReadGroup, QFile::WriteGroup, QFile::ExeGroup)
        + bits(QFile::ReadOther, QFile::WriteOther, QFile::ExeOther);

    const QStorageInfo st(path);
    m["deviceName"] = st.displayName();
    m["deviceFree"] = double(st.bytesAvailable());
    m["deviceTotal"] = double(st.bytesTotal());
    return m;
}

void FileOps::measure(const QStringList &paths, const QString &token)
{
    QPointer<FileOps> self(this);
    QThreadPool::globalInstance()->start([=] {
        int files = 0, folders = 0;
        qint64 total = 0;
        for (const QString &p : paths)
            total += treeSize(p, &files, &folders);
        QMetaObject::invokeMethod(self, [=] {
            if (self)
                emit self->sizeReady(token, double(total), files, folders);
        }, Qt::QueuedConnection);
    });
}

QString FileOps::kindOf(const QString &mime) const
{
    return fileKindFor(QMimeDatabase().mimeTypeForName(mime));
}

QString FileOps::complete(const QString &partial) const
{
    const QFileInfo fi(partial);
    const QString dir = partial.endsWith(u'/') ? partial : fi.absolutePath();
    const QString stem = partial.endsWith(u'/') ? QString() : fi.fileName();
    QStringList hits;
    const auto names = QDir(dir).entryList(QDir::Dirs | QDir::NoDotAndDotDot | (stem.startsWith(u'.') ? QDir::Hidden : QDir::Filters()));
    for (const QString &n : names)
        if (n.startsWith(stem, Qt::CaseInsensitive))
            hits << n;
    if (hits.isEmpty())
        return {};
    QString common = hits.first();
    for (const QString &h : std::as_const(hits)) {
        int i = 0;
        while (i < common.size() && i < h.size() && common.at(i).toLower() == h.at(i).toLower())
            ++i;
        common.truncate(i);
    }
    const QString base = dir.endsWith(u'/') ? dir : dir + u'/';
    return hits.size() == 1 ? base + hits.first() + u'/' : base + common;
}
