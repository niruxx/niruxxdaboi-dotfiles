#pragma once

#include <QDateTime>
#include <QFileSystemWatcher>
#include <QObject>
#include <QPointer>
#include <QRectF>
#include <QTimer>
#include <QVariantMap>

class Highlighter;
#include <QQuickTextDocument>
class QTextDocument;

// One open file: reads and writes it (encoding, line endings, atomic saves),
// notices when something else changes it, picks the syntax definition, and does
// the line-wise edits (indent, comment, move…) as single undo steps on the
// TextEdit's own document.
class Document : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QQuickTextDocument *textDocument READ textDocument WRITE setTextDocument NOTIFY textDocumentChanged)
    Q_PROPERTY(QString path READ path NOTIFY pathChanged)
    Q_PROPERTY(QString title READ title NOTIFY pathChanged)
    Q_PROPERTY(QString folder READ folder NOTIFY pathChanged)
    Q_PROPERTY(bool untitled READ untitled NOTIFY pathChanged)
    Q_PROPERTY(bool modified READ modified NOTIFY modifiedChanged)
    Q_PROPERTY(bool readOnly READ readOnly NOTIFY readOnlyChanged)
    Q_PROPERTY(bool changedOnDisk READ changedOnDisk NOTIFY changedOnDiskChanged)
    Q_PROPERTY(bool deletedOnDisk READ deletedOnDisk NOTIFY changedOnDiskChanged)
    Q_PROPERTY(int lineCount READ lineCount NOTIFY lineCountChanged)
    Q_PROPERTY(QString language READ language WRITE setLanguage NOTIFY languageChanged)
    Q_PROPERTY(QString languageLabel READ languageLabel NOTIFY languageChanged)
    Q_PROPERTY(QString commentMarker READ commentMarker NOTIFY languageChanged)
    Q_PROPERTY(QString lineEnding READ lineEnding WRITE setLineEnding NOTIFY lineEndingChanged)
    Q_PROPERTY(QString encoding READ encoding NOTIFY encodingChanged)
    Q_PROPERTY(QVariantMap colors READ colors WRITE setColors NOTIFY colorsChanged)
    // big files skip highlighting, which would make typing lag
    Q_PROPERTY(bool large READ large NOTIFY languageChanged)

public:
    explicit Document(QObject *parent = nullptr);
    ~Document() override;

    QQuickTextDocument *textDocument() const { return m_quickDoc; }
    void setTextDocument(QQuickTextDocument *doc);

    QString path() const { return m_path; }
    QString title() const;
    QString folder() const;
    bool untitled() const { return m_path.isEmpty(); }
    bool modified() const;
    bool readOnly() const { return m_readOnly; }
    bool changedOnDisk() const { return m_changedOnDisk; }
    bool deletedOnDisk() const { return m_deletedOnDisk; }
    int lineCount() const;
    QString language() const { return m_language; }
    void setLanguage(const QString &name);
    QString languageLabel() const;
    QString commentMarker() const;
    QString lineEnding() const { return m_crlf ? QStringLiteral("CRLF") : QStringLiteral("LF"); }
    void setLineEnding(const QString &e);
    QString encoding() const { return m_encoding; }
    QVariantMap colors() const { return m_colors; }
    void setColors(const QVariantMap &c);
    bool large() const { return m_large; }

    // "" on success, otherwise a message to show
    Q_INVOKABLE QString load(const QString &path);
    Q_INVOKABLE QString save();
    Q_INVOKABLE QString saveAs(const QString &path);
    Q_INVOKABLE QString reload();
    Q_INVOKABLE void keepMine(); // dismiss "changed on disk", keep the edits

    // positions ↔ lines (1-based lines and columns, like the status bar)
    Q_INVOKABLE int lineOf(int pos) const;
    Q_INVOKABLE int columnOf(int pos, int tabWidth) const;
    Q_INVOKABLE int positionOf(int line, int column = 1) const;
    // the whole block (all wrapped lines) around a position, in document coordinates
    Q_INVOKABLE QRectF blockRect(int pos) const;
    Q_INVOKABLE QString leadingSpace(int pos) const;
    Q_INVOKABLE int matchingBracket(int pos) const;
    Q_INVOKABLE QString textRange(int start, int end) const;

    // search; flags: { caseSensitive, wholeWord, regex }
    Q_INVOKABLE QVariantMap find(const QString &text, int from, bool backward, const QVariantMap &flags) const;
    Q_INVOKABLE int countMatches(const QString &text, const QVariantMap &flags) const;
    Q_INVOKABLE QVariantMap replaceOne(const QString &text, const QString &with, int start, int end, const QVariantMap &flags);
    Q_INVOKABLE int replaceAll(const QString &text, const QString &with, const QVariantMap &flags);
    Q_INVOKABLE QString regexError(const QString &text) const;

    // line edits; each returns the new selection { start, end }
    Q_INVOKABLE QVariantMap indent(int start, int end, const QString &unit);
    Q_INVOKABLE QVariantMap dedent(int start, int end, int tabWidth);
    Q_INVOKABLE QVariantMap toggleComment(int start, int end);
    Q_INVOKABLE QVariantMap moveLines(int start, int end, int direction);
    Q_INVOKABLE QVariantMap duplicateLines(int start, int end);
    Q_INVOKABLE QVariantMap deleteLines(int start, int end);
    Q_INVOKABLE QVariantMap changeCase(int start, int end, const QString &mode); // upper | lower | title
    Q_INVOKABLE QVariantMap sortLines(int start, int end);
    Q_INVOKABLE int trimTrailingSpace();

    // languages for the picker: [{ name, label, section }]
    Q_INVOKABLE QVariantList languages() const;

signals:
    void textDocumentChanged();
    void pathChanged();
    void modifiedChanged();
    void readOnlyChanged();
    void changedOnDiskChanged();
    void lineCountChanged();
    void languageChanged();
    void lineEndingChanged();
    void encodingChanged();
    void colorsChanged();
    // reloaded from disk without asking (no unsaved edits)
    void reloaded();

private:
    QTextDocument *doc() const;
    QString plainText() const;
    void setPath(const QString &path);
    void pickLanguage(const QString &firstLine = {});
    void applyLanguage();
    void rememberDisk();
    void checkDisk();
    void updateReadOnly();
    QVariantMap selection(int start, int end) const;

    QPointer<QQuickTextDocument> m_quickDoc;
    Highlighter *m_highlighter = nullptr;
    QString m_path;
    QString m_language;
    QString m_encoding = QStringLiteral("UTF-8");
    bool m_bom = false;
    bool m_crlf = false;
    bool m_readOnly = false;
    bool m_large = false;
    bool m_changedOnDisk = false;
    bool m_deletedOnDisk = false;
    bool m_lineEndingDirty = false;
    int m_lineCount = 1;
    QVariantMap m_colors;

    // what the file looked like when we last read or wrote it
    QDateTime m_diskTime;
    qint64 m_diskSize = -1;
    QFileSystemWatcher m_watcher;
    QTimer m_diskCheck;
};
