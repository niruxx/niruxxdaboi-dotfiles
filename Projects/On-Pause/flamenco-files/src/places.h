#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QTimer>
#include <QVariantList>

// The sidebar: standard folders, bookmarks (the GTK bookmarks file, shared with
// other file managers and file choosers) and drives (lsblk + udisksctl).
class Places : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList standard READ standard CONSTANT)
    Q_PROPERTY(QVariantList bookmarks READ bookmarks NOTIFY bookmarksChanged)
    Q_PROPERTY(QVariantList drives READ drives NOTIFY drivesChanged)

public:
    explicit Places(QObject *parent = nullptr);

    QVariantList standard() const { return m_standard; }
    QVariantList bookmarks() const { return m_bookmarks; }
    QVariantList drives() const { return m_drives; }

    Q_INVOKABLE bool isBookmarked(const QString &path) const;
    Q_INVOKABLE void addBookmark(const QString &path);
    Q_INVOKABLE void removeBookmark(const QString &path);
    Q_INVOKABLE void moveBookmark(int from, int to);
    Q_INVOKABLE void mount(const QString &device);
    Q_INVOKABLE void unmount(const QString &device);
    Q_INVOKABLE void eject(const QString &device);
    Q_INVOKABLE void refreshDrives();
    // an icon for a standard folder (Downloads → download …), or "" for a plain one
    Q_INVOKABLE QString iconFor(const QString &path) const;

signals:
    void bookmarksChanged();
    void drivesChanged();
    void mounted(const QString &mountPoint);
    void failed(const QString &message);

private:
    QString bookmarksFile() const;
    void loadBookmarks();
    void saveBookmarks();
    void udisks(const QStringList &args, const QString &failMessage, bool navigate);

    QVariantList m_standard;
    QVariantList m_bookmarks;
    QVariantList m_drives;
    QHash<QString, QString> m_icons;
    QFileSystemWatcher m_watcher;
    QTimer m_poll;
    bool m_polling = false;
};
