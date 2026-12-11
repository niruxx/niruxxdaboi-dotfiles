#pragma once

#include <QFileSystemModel>
#include <QObject>
#include <QStringList>
#include <QUrl>

// File-system helpers and app-wide state for QML: recent files, the files to
// reopen, hand-offs to Flamenco Files and the terminal, and files sent from a
// second `flamenco-edit` launch (single instance).
class App : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString homePath READ homePath CONSTANT)
    Q_PROPERTY(QStringList recent READ recent NOTIFY recentChanged)
    Q_PROPERTY(QString version READ version CONSTANT)

public:
    explicit App(QObject *parent = nullptr);

    QString homePath() const;
    QStringList recent() const { return m_recent; }
    QString version() const;

    Q_INVOKABLE void addRecent(const QString &path);
    Q_INVOKABLE void removeRecent(const QString &path);
    Q_INVOKABLE void clearRecent();

    Q_INVOKABLE bool exists(const QString &path) const;
    Q_INVOKABLE bool isDir(const QString &path) const;
    Q_INVOKABLE QString fileName(const QString &path) const;
    Q_INVOKABLE QString parentOf(const QString &path) const;
    Q_INVOKABLE QString prettyPath(const QString &path) const;
    Q_INVOKABLE QString toLocalPath(const QUrl &url) const;
    Q_INVOKABLE QUrl toUrl(const QString &path) const;
    // "folder" | "code" | "text" | "image"… for an icon
    Q_INVOKABLE QString kindOf(const QString &path) const { return kindFor(path); }
    static QString kindFor(const QString &path);
    Q_INVOKABLE QString createFile(const QString &folder, const QString &name) const; // "" or error
    Q_INVOKABLE QString createFolder(const QString &folder, const QString &name) const;

    Q_INVOKABLE void showInFiles(const QString &path) const;
    Q_INVOKABLE void openTerminal(const QString &folder, const QString &terminal) const;
    Q_INVOKABLE void openExternally(const QString &path) const;
    Q_INVOKABLE void newWindow(const QStringList &paths = {}) const;
    Q_INVOKABLE void copyText(const QString &text) const;

    // the session: files open when the last window closed
    Q_INVOKABLE QStringList session() const;
    Q_INVOKABLE void saveSession(const QStringList &paths, int current);
    Q_INVOKABLE int sessionCurrent() const;

    // called by the single-instance server
    void receive(const QStringList &paths);

signals:
    void recentChanged();
    void openRequested(const QStringList &paths);

private:
    QStringList m_recent;
};

// The sidebar's folder tree.
class FileTree : public QFileSystemModel
{
    Q_OBJECT
    Q_PROPERTY(QString folder READ folder WRITE setFolder NOTIFY folderChanged)
    Q_PROPERTY(QModelIndex folderIndex READ folderIndex NOTIFY folderChanged)
    Q_PROPERTY(bool showHidden READ showHidden WRITE setShowHidden NOTIFY showHiddenChanged)

public:
    enum Roles { IsDirRole = Qt::UserRole + 100, KindRole };

    explicit FileTree(QObject *parent = nullptr);

    QString folder() const { return m_folder; }
    void setFolder(const QString &path);
    QModelIndex folderIndex() const;
    bool showHidden() const;
    void setShowHidden(bool show);

    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;
    Q_INVOKABLE QString pathAt(const QModelIndex &index) const { return filePath(index); }
    Q_INVOKABLE QModelIndex indexFor(const QString &path) const { return index(path); }

signals:
    void folderChanged();
    void showHiddenChanged();

private:
    QString m_folder;
};
