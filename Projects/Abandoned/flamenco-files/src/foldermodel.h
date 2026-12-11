#pragma once

#include <QAbstractListModel>
#include <QDateTime>
#include <QFileSystemWatcher>
#include <QFutureWatcher>
#include <QSet>
#include <QTimer>

class QMimeType;
QString fileKindFor(const QMimeType &mt);

struct FileEntry
{
    QString name;
    QString path;
    QString mime;
    QString typeName;
    QString kind;
    QDateTime modified;
    qint64 size = 0;
    int childCount = -1;
    bool isDir = false;
    bool isLink = false;
    bool hidden = false;

    bool sameAs(const FileEntry &o) const
    {
        return path == o.path && size == o.size && modified == o.modified && childCount == o.childCount && mime == o.mime && isDir == o.isDir;
    }
};

// One folder's contents (or search results), sorted, filtered and live: the
// view updates in place when files change on disk. Selection lives here too, so
// delegates can bind to it.
class FolderModel : public QAbstractListModel
{
    Q_OBJECT
    Q_PROPERTY(QString path READ path WRITE setPath NOTIFY pathChanged)
    Q_PROPERTY(bool showHidden READ showHidden WRITE setShowHidden NOTIFY showHiddenChanged)
    Q_PROPERTY(QString sortKey READ sortKey WRITE setSortKey NOTIFY sortChanged)
    Q_PROPERTY(bool sortDescending READ sortDescending WRITE setSortDescending NOTIFY sortChanged)
    Q_PROPERTY(bool foldersFirst READ foldersFirst WRITE setFoldersFirst NOTIFY sortChanged)
    Q_PROPERTY(QString filter READ filter WRITE setFilter NOTIFY filterChanged)
    Q_PROPERTY(bool recursive READ recursive WRITE setRecursive NOTIFY filterChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY loadingChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
    Q_PROPERTY(int selectionCount READ selectionCount NOTIFY selectionChanged)
    Q_PROPERTY(qint64 selectionSize READ selectionSize NOTIFY selectionChanged)
    Q_PROPERTY(bool isTrash READ isTrash NOTIFY pathChanged)
    Q_PROPERTY(bool writable READ writable NOTIFY pathChanged)

public:
    enum Roles {
        NameRole = Qt::UserRole + 1,
        PathRole,
        IsDirRole,
        IsLinkRole,
        HiddenRole,
        SizeRole,
        ModifiedRole,
        MimeRole,
        TypeNameRole,
        KindRole,
        ChildCountRole,
        SelectedRole,
        ThumbableRole,
        ParentRole,
    };

    explicit FolderModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString path() const { return m_path; }
    void setPath(const QString &path);
    bool showHidden() const { return m_showHidden; }
    void setShowHidden(bool v);
    QString sortKey() const { return m_sortKey; }
    void setSortKey(const QString &key);
    bool sortDescending() const { return m_sortDescending; }
    void setSortDescending(bool v);
    bool foldersFirst() const { return m_foldersFirst; }
    void setFoldersFirst(bool v);
    QString filter() const { return m_filter; }
    void setFilter(const QString &f);
    bool recursive() const { return m_recursive; }
    void setRecursive(bool v);
    int count() const { return int(m_items.size()); }
    bool loading() const { return m_loading; }
    QString error() const { return m_error; }
    int selectionCount() const { return int(m_selected.size()); }
    qint64 selectionSize() const;
    bool isTrash() const;
    bool writable() const;

    Q_INVOKABLE void reload();
    Q_INVOKABLE QVariantMap get(int row) const;
    Q_INVOKABLE int indexOf(const QString &path) const;
    Q_INVOKABLE int indexOfPrefix(const QString &prefix, int from) const;

    // mode: replace | toggle | range | add
    Q_INVOKABLE void select(int row, const QString &mode = QStringLiteral("replace"));
    Q_INVOKABLE void selectRows(const QList<int> &rows, bool add);
    Q_INVOKABLE void selectPaths(const QStringList &paths);
    Q_INVOKABLE void selectAll();
    Q_INVOKABLE void invertSelection();
    Q_INVOKABLE void clearSelection();
    Q_INVOKABLE bool isSelected(int row) const;
    Q_INVOKABLE QStringList selectedPaths() const;

signals:
    void pathChanged();
    void showHiddenChanged();
    void sortChanged();
    void filterChanged();
    void countChanged();
    void loadingChanged();
    void errorChanged();
    void selectionChanged();
    // after a reload of a new folder finished (the view resets its scroll)
    void loaded();

private:
    void startLoad(bool fresh);
    void applyLoaded(QList<FileEntry> entries, bool fresh);
    void refilter();
    void setItems(QList<FileEntry> items);
    void sortEntries(QList<FileEntry> &list) const;
    bool accepts(const FileEntry &e) const;
    void setLoading(bool v);
    void setError(const QString &e);
    void emitSelectionRows(const QSet<QString> &before);
    bool searching() const { return m_recursive && !m_filter.isEmpty(); }

    QString m_path;
    QList<FileEntry> m_all;    // everything in the folder (or every search hit)
    QList<FileEntry> m_items;  // what's shown
    QSet<QString> m_selected;  // paths
    QString m_anchor;          // range selection starts here
    bool m_showHidden = false;
    QString m_sortKey = QStringLiteral("name");
    bool m_sortDescending = false;
    bool m_foldersFirst = true;
    QString m_filter;
    bool m_recursive = false;
    bool m_loading = false;
    QString m_error;

    quint64 m_generation = 0;
    QFileSystemWatcher m_watcher;
    QTimer m_refresh;
    QTimer m_searchDelay;
};
