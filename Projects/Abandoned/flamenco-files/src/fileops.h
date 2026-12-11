#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QVariantList>
#include <atomic>
#include <functional>
#include <memory>

// Everything that changes files: copy / move jobs with progress, trash (with
// undo), rename, new files and folders, archives, the clipboard, and opening
// things in other apps.
class FileOps : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList jobs READ jobs NOTIFY jobsChanged)
    Q_PROPERTY(bool clipboardHasFiles READ clipboardHasFiles NOTIFY clipboardChanged)
    Q_PROPERTY(bool clipboardIsCut READ clipboardIsCut NOTIFY clipboardChanged)
    Q_PROPERTY(int clipboardCount READ clipboardCount NOTIFY clipboardChanged)
    Q_PROPERTY(bool trashEmpty READ trashEmpty NOTIFY trashChanged)
    Q_PROPERTY(bool canUndo READ canUndo NOTIFY undoChanged)
    Q_PROPERTY(QString undoLabel READ undoLabel NOTIFY undoChanged)
    Q_PROPERTY(QString homePath READ homePath CONSTANT)
    Q_PROPERTY(QString trashPath READ trashPath CONSTANT)

public:
    explicit FileOps(QObject *parent = nullptr);

    QVariantList jobs() const;
    bool clipboardHasFiles() const;
    bool clipboardIsCut() const;
    int clipboardCount() const;
    bool trashEmpty() const;
    bool canUndo() const { return bool(m_undo); }
    QString undoLabel() const { return m_undoLabel; }
    QString homePath() const;
    QString trashPath() const;

    // jobs (run in the background, show in the jobs list)
    Q_INVOKABLE void copy(const QStringList &sources, const QString &destDir);
    Q_INVOKABLE void move(const QStringList &sources, const QString &destDir);
    // drag and drop: move on the same drive, copy across drives (copy = force a copy)
    Q_INVOKABLE void drop(const QStringList &sources, const QString &destDir, bool copy);
    Q_INVOKABLE void trash(const QStringList &paths);
    Q_INVOKABLE void deletePermanently(const QStringList &paths);
    Q_INVOKABLE void restore(const QStringList &trashedPaths);
    Q_INVOKABLE void emptyTrash();
    Q_INVOKABLE void extract(const QStringList &archives, const QString &destDir);
    Q_INVOKABLE void compress(const QStringList &paths, const QString &archivePath);
    Q_INVOKABLE void cancelJob(int id);
    Q_INVOKABLE void dismissJob(int id);
    Q_INVOKABLE void undo();

    // quick ones: return an error message, or "" when it worked
    Q_INVOKABLE QString rename(const QString &path, const QString &newName);
    Q_INVOKABLE QString newFolder(const QString &dir, const QString &name);
    Q_INVOKABLE QString newFile(const QString &dir, const QString &name);
    Q_INVOKABLE QString makeLink(const QString &target, const QString &dir);
    Q_INVOKABLE QString setExecutable(const QString &path, bool on);

    Q_INVOKABLE void copyToClipboard(const QStringList &paths, bool cut);
    Q_INVOKABLE void copyText(const QString &text);
    Q_INVOKABLE void paste(const QString &destDir);

    Q_INVOKABLE void open(const QString &path);
    Q_INVOKABLE void newWindow(const QString &path);
    Q_INVOKABLE void openTerminal(const QString &dir, const QString &terminal);

    // info
    Q_INVOKABLE QString uniqueName(const QString &dir, const QString &name) const;
    Q_INVOKABLE QString formatSize(double bytes) const;
    Q_INVOKABLE bool exists(const QString &path) const;
    Q_INVOKABLE bool isDir(const QString &path) const;
    Q_INVOKABLE bool isArchive(const QString &path) const;
    Q_INVOKABLE QString parentOf(const QString &path) const;
    Q_INVOKABLE QString normalize(const QString &typed, const QString &base) const;
    Q_INVOKABLE QVariantMap info(const QString &path) const;
    Q_INVOKABLE QString kindOf(const QString &mime) const;
    // Tab in the path bar: the folder name completed as far as it is unambiguous
    Q_INVOKABLE QString complete(const QString &partial) const;
    Q_INVOKABLE QString trashOrigin(const QString &trashedPath) const;
    Q_INVOKABLE QStringList urlsToPaths(const QVariant &urls) const;
    // total size of folders, in the background → sizeReady
    Q_INVOKABLE void measure(const QStringList &paths, const QString &token);

signals:
    void jobsChanged();
    void clipboardChanged();
    void trashChanged();
    void undoChanged();
    void sizeReady(const QString &token, double bytes, int files, int folders);
    // a short message for the user (snackbar), with an optional action
    void notify(const QString &message, const QString &action);
    void failed(const QString &message);

private:
    struct Job
    {
        int id = 0;
        QString title;
        QString detail;
        QString icon;
        double progress = -1; // -1 = indeterminate
        bool done = false;
        QString error;
        std::shared_ptr<std::atomic<bool>> cancel = std::make_shared<std::atomic<bool>>(false);
    };

    int startJob(const QString &title, const QString &icon);
    void updateJob(int id, double progress, const QString &detail);
    void finishJob(int id, const QString &error, const QString &doneMessage);
    void transfer(const QStringList &sources, const QString &destDir, bool move);
    void runProcessJob(const QString &title, const QString &icon, const QString &program, const QStringList &args, const QString &workDir, const QString &doneMessage);
    void setUndo(const QString &label, std::function<void()> fn);

    QList<Job> m_jobs;
    int m_nextId = 1;
    std::function<void()> m_undo;
    QString m_undoLabel;
    QFileSystemWatcher m_trashWatcher;
};
