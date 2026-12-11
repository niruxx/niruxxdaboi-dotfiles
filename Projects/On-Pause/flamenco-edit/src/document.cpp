#include "document.h"
#include "highlighter.h"

#include <KSyntaxHighlighting/Definition>

#include <QAbstractTextDocumentLayout>
#include <QCollator>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QMimeDatabase>
#include <QQuickTextDocument>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStringDecoder>
#include <QStringEncoder>
#include <QTextBlock>
#include <QTextCursor>
#include <QTextDocument>

#include <algorithm>

namespace {

constexpr qint64 maxFileSize = 64 * 1024 * 1024;
constexpr qsizetype largeText = 3 * 1024 * 1024;

// the language for a script without an extension, from its #! line
QString languageForShebang(const QString &line)
{
    if (!line.startsWith(QLatin1String("#!")))
        return {};
    static const QList<QPair<QString, QString>> map{
        {"bash", "Bash"}, {"zsh", "Zsh"}, {"fish", "Fish"}, {"sh", "Bash"}, {"dash", "Bash"},
        {"python", "Python"}, {"node", "JavaScript"}, {"deno", "TypeScript"}, {"perl", "Perl"},
        {"ruby", "Ruby"}, {"lua", "Lua"}, {"php", "PHP/PHP"}, {"awk", "AWK"}, {"tclsh", "Tcl/Tk"},
    };
    // "#!/usr/bin/env -S python3 -u" → python3
    QStringList parts = line.mid(2).split(QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts);
    while (!parts.isEmpty() && (parts.first().endsWith(QLatin1String("/env")) || parts.first().startsWith(u'-')))
        parts.removeFirst();
    if (parts.isEmpty())
        return {};
    const QString prog = parts.first().section(u'/', -1);
    for (const auto &[key, lang] : map)
        if (prog == key || (prog.startsWith(key) && prog.mid(key.size()).contains(QRegularExpression(QStringLiteral("^[0-9.]+$")))))
            return lang;
    return {};
}

QTextDocument::FindFlags findFlags(const QVariantMap &flags, bool backward)
{
    QTextDocument::FindFlags f;
    if (flags.value(QStringLiteral("caseSensitive")).toBool())
        f |= QTextDocument::FindCaseSensitively;
    if (flags.value(QStringLiteral("wholeWord")).toBool())
        f |= QTextDocument::FindWholeWords;
    if (backward)
        f |= QTextDocument::FindBackward;
    return f;
}

QRegularExpression searchRegex(const QString &text, const QVariantMap &flags)
{
    QString pattern = flags.value(QStringLiteral("regex")).toBool() ? text : QRegularExpression::escape(text);
    if (flags.value(QStringLiteral("wholeWord")).toBool())
        pattern = QStringLiteral("\\b(?:%1)\\b").arg(pattern);
    QRegularExpression re(pattern);
    if (!flags.value(QStringLiteral("caseSensitive")).toBool())
        re.setPatternOptions(QRegularExpression::CaseInsensitiveOption);
    return re;
}

// the first and last block a selection touches; a selection that ends at the very
// start of a line doesn't take that line along
QPair<QTextBlock, QTextBlock> blockRange(QTextDocument *doc, int start, int end)
{
    if (end < start)
        std::swap(start, end);
    const QTextBlock first = doc->findBlock(start);
    QTextBlock last = doc->findBlock(end);
    if (end > start && last != first && end == last.position())
        last = last.previous();
    return {first, last};
}

int blockEnd(const QTextBlock &b)
{
    return b.position() + b.length() - 1;
}

} // namespace

Document::Document(QObject *parent)
    : QObject(parent)
{
    m_diskCheck.setSingleShot(true);
    m_diskCheck.setInterval(250);
    connect(&m_diskCheck, &QTimer::timeout, this, &Document::checkDisk);
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, &m_diskCheck, qOverload<>(&QTimer::start));
    // atomic saves by other programs replace the file; the folder still reports it
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, &m_diskCheck, qOverload<>(&QTimer::start));
}

Document::~Document() = default;

QTextDocument *Document::doc() const
{
    return m_quickDoc ? m_quickDoc->textDocument() : nullptr;
}

void Document::setTextDocument(QQuickTextDocument *quickDoc)
{
    if (m_quickDoc == quickDoc)
        return;
    if (doc())
        doc()->disconnect(this);
    delete m_highlighter;
    m_highlighter = nullptr;
    m_quickDoc = quickDoc;

    if (QTextDocument *d = doc()) {
        d->setUndoRedoEnabled(true);
        connect(d, &QTextDocument::modificationChanged, this, &Document::modifiedChanged);
        connect(d, &QTextDocument::blockCountChanged, this, [this](int n) {
            if (n == m_lineCount)
                return;
            m_lineCount = n;
            emit lineCountChanged();
        });
        m_highlighter = new Highlighter(d);
        if (!m_colors.isEmpty())
            m_highlighter->setColors(m_colors);
        applyLanguage();
    }
    emit textDocumentChanged();
}

QString Document::plainText() const
{
    if (!doc())
        return {};
    // not toPlainText(): that turns non-breaking spaces into plain ones
    QString t = doc()->toRawText();
    t.replace(QChar::ParagraphSeparator, u'\n');
    t.remove(QChar(0xfdd0));
    t.remove(QChar(0xfdd1));
    return t;
}

QString Document::title() const
{
    return m_path.isEmpty() ? QString() : QFileInfo(m_path).fileName();
}

QString Document::folder() const
{
    return m_path.isEmpty() ? QString() : QFileInfo(m_path).absolutePath();
}

bool Document::modified() const
{
    return (doc() && doc()->isModified()) || m_lineEndingDirty;
}

int Document::lineCount() const
{
    return doc() ? doc()->blockCount() : 1;
}

void Document::setPath(const QString &path)
{
    const QString clean = path.isEmpty() ? QString() : QFileInfo(path).absoluteFilePath();
    if (!m_watcher.files().isEmpty())
        m_watcher.removePaths(m_watcher.files());
    if (!m_watcher.directories().isEmpty())
        m_watcher.removePaths(m_watcher.directories());
    const bool changed = clean != m_path;
    m_path = clean;
    if (!m_path.isEmpty()) {
        if (QFileInfo::exists(m_path))
            m_watcher.addPath(m_path);
        m_watcher.addPath(QFileInfo(m_path).absolutePath());
    }
    updateReadOnly();
    if (changed)
        emit pathChanged();
}

void Document::updateReadOnly()
{
    bool ro = false;
    if (!m_path.isEmpty()) {
        const QFileInfo fi(m_path);
        ro = fi.exists() ? !fi.isWritable() : !QFileInfo(fi.absolutePath()).isWritable();
    }
    if (ro == m_readOnly)
        return;
    m_readOnly = ro;
    emit readOnlyChanged();
}

void Document::rememberDisk()
{
    const QFileInfo fi(m_path);
    m_diskTime = fi.exists() ? fi.lastModified() : QDateTime();
    m_diskSize = fi.exists() ? fi.size() : -1;
    if (m_changedOnDisk || m_deletedOnDisk) {
        m_changedOnDisk = m_deletedOnDisk = false;
        emit changedOnDiskChanged();
    }
}

void Document::checkDisk()
{
    if (m_path.isEmpty())
        return;
    const QFileInfo fi(m_path);
    if (!fi.exists()) {
        // only tell once; it may come back (some programs delete, then write)
        if (m_diskSize >= 0 && !m_deletedOnDisk) {
            m_deletedOnDisk = m_changedOnDisk = true;
            emit changedOnDiskChanged();
        }
        return;
    }
    if (!m_watcher.files().contains(m_path))
        m_watcher.addPath(m_path);
    updateReadOnly();
    if (fi.lastModified() == m_diskTime && fi.size() == m_diskSize) {
        if (m_deletedOnDisk) {
            m_deletedOnDisk = m_changedOnDisk = false;
            emit changedOnDiskChanged();
        }
        return;
    }
    if (!modified()) {
        if (reload().isEmpty())
            emit reloaded();
        return;
    }
    m_deletedOnDisk = false;
    if (!m_changedOnDisk) {
        m_changedOnDisk = true;
        emit changedOnDiskChanged();
    }
}

QString Document::load(const QString &path)
{
    if (!doc())
        return tr("The editor isn't ready");
    QFile f(path);
    const QFileInfo fi(path);
    if (fi.isDir())
        return tr("“%1” is a folder").arg(fi.fileName());
    if (fi.exists() && fi.size() > maxFileSize)
        return tr("“%1” is too big to open (%2 MB)").arg(fi.fileName()).arg(fi.size() / (1024 * 1024));

    QByteArray data;
    if (fi.exists()) {
        if (!f.open(QIODevice::ReadOnly))
            return tr("Couldn't open “%1”: %2").arg(fi.fileName(), f.errorString());
        data = f.readAll();
    }

    // encoding: a byte order mark, else UTF-8 if it decodes cleanly, else Latin-1
    QString text;
    QString encoding = QStringLiteral("UTF-8");
    bool bom = false;
    if (data.startsWith("\xEF\xBB\xBF")) {
        bom = true;
        data.remove(0, 3);
    } else if (data.startsWith("\xFF\xFE") || data.startsWith("\xFE\xFF")) {
        encoding = data.startsWith("\xFF\xFE") ? QStringLiteral("UTF-16LE") : QStringLiteral("UTF-16BE");
        bom = true;
    }
    if (encoding == QLatin1String("UTF-8")) {
        if (data.left(8000).contains('\0'))
            return tr("“%1” looks like a binary file").arg(fi.fileName());
        QStringDecoder dec(QStringDecoder::Utf8);
        text = dec.decode(data);
        if (dec.hasError()) {
            encoding = QStringLiteral("ISO-8859-1");
            text = QString::fromLatin1(data);
        }
    } else {
        QStringDecoder dec(encoding == QLatin1String("UTF-16LE") ? QStringDecoder::Utf16LE : QStringDecoder::Utf16BE, QStringDecoder::Flag::ConvertInitialBom);
        text = dec.decode(data);
        if (!text.isEmpty() && text.at(0) == QChar::ByteOrderMark)
            text.remove(0, 1);
    }

    // line endings: whatever most lines use
    const qsizetype crlf = text.count(QLatin1String("\r\n"));
    const qsizetype lf = text.count(u'\n') - crlf;
    const bool useCrlf = crlf > lf;
    if (crlf > 0)
        text.replace(QLatin1String("\r\n"), QLatin1String("\n"));

    const bool wasLarge = m_large;
    m_large = text.size() > largeText;
    // highlighting off while the text goes in; it runs once afterwards
    if (m_highlighter)
        m_highlighter->setDefinition(KSyntaxHighlighting::Definition());
    doc()->setPlainText(text);
    doc()->setModified(false);

    if (m_encoding != encoding) {
        m_encoding = encoding;
        emit encodingChanged();
    }
    m_bom = bom;
    if (m_crlf != useCrlf || m_lineEndingDirty) {
        m_crlf = useCrlf;
        m_lineEndingDirty = false;
        emit lineEndingChanged();
    }
    setPath(path);
    rememberDisk();
    pickLanguage(text.left(text.indexOf(u'\n')));
    if (wasLarge != m_large)
        emit languageChanged();
    emit modifiedChanged();
    return {};
}

QString Document::reload()
{
    return m_path.isEmpty() ? QString() : load(m_path);
}

void Document::keepMine()
{
    // saving later overwrites what's on disk; until then, don't ask again
    const QFileInfo fi(m_path);
    m_diskTime = fi.exists() ? fi.lastModified() : QDateTime();
    m_diskSize = fi.exists() ? fi.size() : -1;
    if (fi.exists()) {
        m_changedOnDisk = m_deletedOnDisk = false;
        emit changedOnDiskChanged();
    }
}

QString Document::save()
{
    if (m_path.isEmpty())
        return tr("Choose where to save this document");
    if (!doc())
        return tr("The editor isn't ready");

    QString text = plainText();
    if (m_crlf)
        text.replace(u'\n', QLatin1String("\r\n"));

    QByteArray data;
    if (m_encoding == QLatin1String("ISO-8859-1")) {
        QStringEncoder enc(QStringEncoder::Latin1);
        data = enc.encode(text);
        // characters Latin-1 can't hold: switch to UTF-8 rather than lose them
        if (enc.hasError()) {
            m_encoding = QStringLiteral("UTF-8");
            emit encodingChanged();
        }
    }
    if (m_encoding.startsWith(QLatin1String("UTF-16"))) {
        QStringEncoder enc(m_encoding == QLatin1String("UTF-16LE") ? QStringEncoder::Utf16LE : QStringEncoder::Utf16BE,
                           m_bom ? QStringEncoder::Flag::WriteBom : QStringEncoder::Flag::Default);
        data = enc.encode(text);
    } else if (m_encoding == QLatin1String("UTF-8")) {
        data = text.toUtf8();
        if (m_bom)
            data.prepend("\xEF\xBB\xBF");
    }

    // write through symlinks (dotfiles), not over them
    const QFileInfo fi(m_path);
    const QString target = fi.isSymLink() && fi.exists() ? fi.canonicalFilePath() : m_path;
    QSaveFile f(target);
    // a writable file in a folder we can't write to can't be replaced atomically
    f.setDirectWriteFallback(true);
    if (!f.open(QIODevice::WriteOnly))
        return tr("Couldn't save “%1”: %2").arg(fi.fileName(), f.errorString());
    if (f.write(data) != data.size() || !f.commit())
        return tr("Couldn't save “%1”: %2").arg(fi.fileName(), f.errorString());

    doc()->setModified(false);
    m_lineEndingDirty = false;
    setPath(m_path); // a new file: watch it now that it exists
    rememberDisk();
    emit modifiedChanged();
    return {};
}

QString Document::saveAs(const QString &path)
{
    const QString old = m_path;
    const bool wasUntitled = m_path.isEmpty();
    setPath(path);
    const QString err = save();
    if (!err.isEmpty()) {
        setPath(old);
        return err;
    }
    // a new name can mean a new language (untitled → script.py)
    const QString suffixBefore = QFileInfo(old).suffix();
    if (wasUntitled || suffixBefore != QFileInfo(path).suffix())
        pickLanguage(doc() ? doc()->firstBlock().text() : QString());
    return {};
}

// ── language ──

void Document::pickLanguage(const QString &firstLine)
{
    auto &repo = Highlighter::repository();
    KSyntaxHighlighting::Definition def;
    if (!m_path.isEmpty())
        def = repo.definitionForFileName(m_path);
    if (!def.isValid()) {
        const QString lang = languageForShebang(firstLine);
        if (!lang.isEmpty())
            def = repo.definitionForName(lang);
    }
    if (!def.isValid() && !m_path.isEmpty() && QFileInfo::exists(m_path)) {
        const QMimeType mime = QMimeDatabase().mimeTypeForFile(m_path);
        def = repo.definitionForMimeType(mime.name());
    }
    const QString name = def.isValid() ? def.name() : QString();
    if (name == m_language) {
        applyLanguage();
        return;
    }
    m_language = name;
    applyLanguage();
    emit languageChanged();
}

void Document::setLanguage(const QString &name)
{
    if (name == m_language)
        return;
    m_language = name;
    applyLanguage();
    emit languageChanged();
}

void Document::applyLanguage()
{
    if (!m_highlighter)
        return;
    KSyntaxHighlighting::Definition def;
    if (!m_language.isEmpty() && !m_large)
        def = Highlighter::repository().definitionForName(m_language);
    if (def != m_highlighter->definition())
        m_highlighter->setDefinition(def);
}

QString Document::languageLabel() const
{
    if (m_language.isEmpty())
        return tr("Plain text");
    const auto def = Highlighter::repository().definitionForName(m_language);
    return def.isValid() ? def.translatedName() : m_language;
}

QString Document::commentMarker() const
{
    if (m_language.isEmpty())
        return {};
    return Highlighter::repository().definitionForName(m_language).singleLineCommentMarker();
}

QVariantList Document::languages() const
{
    auto defs = Highlighter::repository().definitions();
    defs.erase(std::remove_if(defs.begin(), defs.end(), [](const auto &d) { return d.isHidden(); }), defs.end());
    QCollator coll;
    coll.setCaseSensitivity(Qt::CaseInsensitive);
    std::sort(defs.begin(), defs.end(), [&](const auto &a, const auto &b) { return coll.compare(a.translatedName(), b.translatedName()) < 0; });
    QVariantList out;
    out.reserve(defs.size() + 1);
    out << QVariantMap{{"name", QString()}, {"label", tr("Plain text")}, {"section", QString()}};
    for (const auto &d : defs)
        out << QVariantMap{{"name", d.name()}, {"label", d.translatedName()}, {"section", d.translatedSection()}};
    return out;
}

void Document::setLineEnding(const QString &e)
{
    const bool crlf = e.compare(QLatin1String("CRLF"), Qt::CaseInsensitive) == 0;
    if (crlf == m_crlf)
        return;
    m_crlf = crlf;
    m_lineEndingDirty = true;
    emit lineEndingChanged();
    emit modifiedChanged();
}

void Document::setColors(const QVariantMap &c)
{
    if (c == m_colors)
        return;
    m_colors = c;
    if (m_highlighter && !c.isEmpty())
        m_highlighter->setColors(c);
    emit colorsChanged();
}

// ── positions ──

int Document::lineOf(int pos) const
{
    return doc() ? doc()->findBlock(pos).blockNumber() + 1 : 1;
}

int Document::columnOf(int pos, int tabWidth) const
{
    if (!doc())
        return 1;
    const QTextBlock b = doc()->findBlock(pos);
    const QString t = b.text().left(pos - b.position());
    int col = 0;
    for (const QChar c : t)
        col = c == u'\t' ? (col / tabWidth + 1) * tabWidth : col + 1;
    return col + 1;
}

int Document::positionOf(int line, int column) const
{
    if (!doc())
        return 0;
    QTextBlock b = doc()->findBlockByNumber(std::clamp(line, 1, doc()->blockCount()) - 1);
    return b.position() + std::clamp(column - 1, 0, b.length() - 1);
}

QRectF Document::blockRect(int pos) const
{
    if (!doc())
        return {};
    return doc()->documentLayout()->blockBoundingRect(doc()->findBlock(pos));
}

QString Document::leadingSpace(int pos) const
{
    if (!doc())
        return {};
    const QString t = doc()->findBlock(pos).text();
    qsizetype i = 0;
    while (i < t.size() && (t.at(i) == u' ' || t.at(i) == u'\t'))
        ++i;
    return t.left(i);
}

QString Document::textRange(int start, int end) const
{
    if (!doc())
        return {};
    QTextCursor c(doc());
    c.setPosition(std::clamp(start, 0, doc()->characterCount() - 1));
    c.setPosition(std::clamp(end, 0, doc()->characterCount() - 1), QTextCursor::KeepAnchor);
    return c.selectedText().replace(QChar::ParagraphSeparator, u'\n');
}

int Document::matchingBracket(int pos) const
{
    if (!doc())
        return -1;
    static const QString open = QStringLiteral("([{"), close = QStringLiteral(")]}");
    auto at = [&](int p) { return p >= 0 && p < doc()->characterCount() ? doc()->characterAt(p) : QChar(); };
    // the bracket right after the cursor, else the one right before it
    for (int p : {pos, pos - 1}) {
        const QChar c = at(p);
        int dir = 0;
        qsizetype kind = open.indexOf(c);
        if (kind >= 0)
            dir = 1;
        else if ((kind = close.indexOf(c)) >= 0)
            dir = -1;
        if (!dir)
            continue;
        const QChar mine = c, theirs = dir > 0 ? close.at(kind) : open.at(kind);
        int depth = 0;
        for (int q = p, steps = 0; q >= 0 && q < doc()->characterCount() && steps < 200000; q += dir, ++steps) {
            const QChar x = at(q);
            if (x == mine)
                ++depth;
            else if (x == theirs && --depth == 0)
                return q;
        }
        return -1;
    }
    return -1;
}

// ── search ──

QVariantMap Document::find(const QString &text, int from, bool backward, const QVariantMap &flags) const
{
    if (!doc() || text.isEmpty())
        return {};
    const bool regex = flags.value(QStringLiteral("regex")).toBool();
    const QRegularExpression re = searchRegex(text, flags);
    if (regex && !re.isValid())
        return {};
    auto run = [&](int at) {
        // the regex path handles case and whole words itself
        return regex ? doc()->find(re, at, backward ? QTextDocument::FindBackward : QTextDocument::FindFlags())
                     : doc()->find(text, at, findFlags(flags, backward));
    };
    QTextCursor c = run(from);
    bool wrapped = false;
    if (c.isNull()) {
        c = run(backward ? doc()->characterCount() - 1 : 0);
        wrapped = true;
    }
    if (c.isNull())
        return {};
    return {{"start", c.selectionStart()}, {"end", c.selectionEnd()}, {"wrapped", wrapped}};
}

int Document::countMatches(const QString &text, const QVariantMap &flags) const
{
    if (!doc() || text.isEmpty())
        return 0;
    const bool regex = flags.value(QStringLiteral("regex")).toBool();
    const QRegularExpression re = searchRegex(text, flags);
    if (!re.isValid())
        return 0;
    if (!regex && flags.value(QStringLiteral("caseSensitive")).toBool() && !flags.value(QStringLiteral("wholeWord")).toBool())
        return int(plainText().count(text));
    int n = 0;
    auto it = re.globalMatch(plainText());
    while (it.hasNext() && n < 99999) {
        if (it.next().capturedLength() > 0)
            ++n;
    }
    return n;
}

QString Document::regexError(const QString &text) const
{
    const QRegularExpression re(text);
    return re.isValid() ? QString() : re.errorString();
}

QVariantMap Document::replaceOne(const QString &text, const QString &with, int start, int end, const QVariantMap &flags)
{
    if (!doc() || text.isEmpty())
        return {};
    const QRegularExpression re = searchRegex(text, flags);
    // the selection is a match: replace it, then go on to the next one
    if (end > start && re.isValid()) {
        const QString selected = textRange(start, end);
        const auto m = re.match(selected);
        if (m.hasMatch() && m.capturedStart() == 0 && m.capturedLength() == selected.size()) {
            QString replacement = with;
            if (flags.value(QStringLiteral("regex")).toBool())
                replacement = QString(selected).replace(re, with);
            QTextCursor c(doc());
            c.setPosition(start);
            c.setPosition(end, QTextCursor::KeepAnchor);
            c.insertText(replacement);
            start = end = c.position();
        }
    }
    return find(text, end, false, flags);
}

int Document::replaceAll(const QString &text, const QString &with, const QVariantMap &flags)
{
    if (!doc() || text.isEmpty())
        return 0;
    const QRegularExpression re = searchRegex(text, flags);
    if (!re.isValid())
        return 0;
    const bool regex = flags.value(QStringLiteral("regex")).toBool();
    QTextCursor edit(doc());
    edit.beginEditBlock();
    int n = 0;
    // block by block, so a regex never matches across lines (like find())
    for (QTextBlock b = doc()->firstBlock(); b.isValid(); b = b.next()) {
        const QString line = b.text();
        QList<QPair<QRegularExpressionMatch, QString>> hits;
        auto it = re.globalMatch(line);
        while (it.hasNext()) {
            const auto m = it.next();
            if (m.capturedLength() == 0)
                continue;
            hits.append({m, regex ? m.captured(0).replace(re, with) : with});
        }
        // back to front, so earlier positions stay valid
        for (auto h = hits.crbegin(); h != hits.crend(); ++h) {
            edit.setPosition(b.position() + int(h->first.capturedStart()));
            edit.setPosition(b.position() + int(h->first.capturedEnd()), QTextCursor::KeepAnchor);
            edit.insertText(h->second);
            ++n;
        }
    }
    edit.endEditBlock();
    return n;
}

// ── line edits ──

QVariantMap Document::selection(int start, int end) const
{
    return {{"start", start}, {"end", end}};
}

QVariantMap Document::indent(int start, int end, const QString &unit)
{
    if (!doc())
        return {};
    const auto [first, last] = blockRange(doc(), start, end);
    QTextCursor c(doc());
    c.beginEditBlock();
    for (QTextBlock b = first;; b = b.next()) {
        // empty lines stay empty
        if (b.length() > 1) {
            c.setPosition(b.position());
            c.insertText(unit);
        }
        if (b == last)
            break;
    }
    c.endEditBlock();
    return selection(first.position(), blockEnd(last));
}

QVariantMap Document::dedent(int start, int end, int tabWidth)
{
    if (!doc())
        return {};
    const auto [first, last] = blockRange(doc(), start, end);
    QTextCursor c(doc());
    c.beginEditBlock();
    int removedOnFirst = 0;
    for (QTextBlock b = first;; b = b.next()) {
        const QString t = b.text();
        int n = 0;
        if (t.startsWith(u'\t'))
            n = 1;
        else
            while (n < tabWidth && n < t.size() && t.at(n) == u' ')
                ++n;
        if (n > 0) {
            c.setPosition(b.position());
            c.setPosition(b.position() + n, QTextCursor::KeepAnchor);
            c.removeSelectedText();
        }
        if (b == first)
            removedOnFirst = n;
        if (b == last)
            break;
    }
    c.endEditBlock();
    if (start == end) {
        const int p = std::max(first.position(), start - removedOnFirst);
        return selection(p, p);
    }
    return selection(first.position(), blockEnd(last));
}

QVariantMap Document::toggleComment(int start, int end)
{
    if (!doc() || m_language.isEmpty())
        return {};
    const auto def = Highlighter::repository().definitionForName(m_language);
    const auto [first, last] = blockRange(doc(), start, end);
    const QString marker = def.singleLineCommentMarker();
    QTextCursor c(doc());

    if (marker.isEmpty()) {
        // only block comments (HTML, CSS…): wrap the lines in one
        const auto [open, close] = def.multiLineCommentMarker();
        if (open.isEmpty())
            return {};
        const int from = first.position(), to = blockEnd(last);
        const QString body = textRange(from, to);
        const QString trimmed = body.trimmed();
        c.beginEditBlock();
        c.setPosition(from);
        c.setPosition(to, QTextCursor::KeepAnchor);
        if (trimmed.startsWith(open) && trimmed.endsWith(close)) {
            const qsizetype lead = body.indexOf(open);
            QString inner = trimmed.mid(open.size(), trimmed.size() - open.size() - close.size());
            if (inner.startsWith(u' '))
                inner.remove(0, 1);
            if (inner.endsWith(u' '))
                inner.chop(1);
            c.insertText(body.left(lead) + inner);
        } else {
            const QString lead = leadingSpace(from);
            c.insertText(lead + open + u' ' + body.mid(lead.size()) + u' ' + close);
        }
        c.endEditBlock();
        return selection(from, c.position());
    }

    // comment out unless every non-empty line already is
    bool allCommented = true;
    int indent = INT_MAX;
    for (QTextBlock b = first;; b = b.next()) {
        const QString t = b.text();
        const QString lead = leadingSpace(b.position());
        if (lead.size() < t.size()) {
            indent = std::min(indent, int(lead.size()));
            if (!t.mid(lead.size()).startsWith(marker))
                allCommented = false;
        }
        if (b == last)
            break;
    }
    if (indent == INT_MAX)
        indent = 0;
    if (def.singleLineCommentPosition() == KSyntaxHighlighting::CommentPosition::StartOfLine)
        indent = 0;

    c.beginEditBlock();
    for (QTextBlock b = first;; b = b.next()) {
        const QString t = b.text();
        const int lead = int(leadingSpace(b.position()).size());
        if (allCommented) {
            if (t.mid(lead).startsWith(marker)) {
                int n = int(marker.size());
                if (t.mid(lead + n).startsWith(u' '))
                    ++n;
                c.setPosition(b.position() + lead);
                c.setPosition(b.position() + lead + n, QTextCursor::KeepAnchor);
                c.removeSelectedText();
            }
        } else if (lead < t.size() || first == last) {
            c.setPosition(b.position() + std::min(indent, int(t.size())));
            c.insertText(marker + u' ');
        }
        if (b == last)
            break;
    }
    c.endEditBlock();
    if (start == end) {
        const QTextBlock b = doc()->findBlock(first.position());
        return selection(blockEnd(b), blockEnd(b));
    }
    return selection(first.position(), blockEnd(last));
}

QVariantMap Document::moveLines(int start, int end, int direction)
{
    if (!doc())
        return {};
    const auto [first, last] = blockRange(doc(), start, end);
    const QTextBlock other = direction < 0 ? first.previous() : last.next();
    if (!other.isValid())
        return selection(start, end);
    const QString chunk = textRange(first.position(), blockEnd(last));
    const QString neighbour = other.text();
    const int shift = int(neighbour.size()) + 1;

    QTextCursor c(doc());
    c.beginEditBlock();
    if (direction < 0) {
        c.setPosition(other.position());
        c.setPosition(blockEnd(last), QTextCursor::KeepAnchor);
        c.insertText(chunk + u'\n' + neighbour);
    } else {
        c.setPosition(first.position());
        c.setPosition(blockEnd(other), QTextCursor::KeepAnchor);
        c.insertText(neighbour + u'\n' + chunk);
    }
    c.endEditBlock();
    const int d = direction < 0 ? -shift : shift;
    return selection(start + d, end + d);
}

QVariantMap Document::duplicateLines(int start, int end)
{
    if (!doc())
        return {};
    const auto [first, last] = blockRange(doc(), start, end);
    const QString chunk = textRange(first.position(), blockEnd(last));
    QTextCursor c(doc());
    c.setPosition(blockEnd(last));
    c.insertText(u'\n' + chunk);
    const int d = int(chunk.size()) + 1;
    return selection(start + d, end + d);
}

QVariantMap Document::deleteLines(int start, int end)
{
    if (!doc())
        return {};
    const auto [first, last] = blockRange(doc(), start, end);
    QTextCursor c(doc());
    int from = first.position();
    int to = blockEnd(last) + 1;
    // the last line has no newline after it: take the one before instead
    if (!last.next().isValid()) {
        to = blockEnd(last);
        from = std::max(0, from - (first.previous().isValid() ? 1 : 0));
    }
    c.setPosition(from);
    c.setPosition(to, QTextCursor::KeepAnchor);
    c.removeSelectedText();
    const int p = doc()->findBlock(from).position();
    return selection(p, p);
}

QVariantMap Document::changeCase(int start, int end, const QString &mode)
{
    if (!doc() || start == end)
        return selection(start, end);
    QString t = textRange(start, end);
    if (mode == QLatin1String("upper")) {
        t = t.toUpper();
    } else if (mode == QLatin1String("lower")) {
        t = t.toLower();
    } else {
        bool startOfWord = true;
        for (QChar &ch : t) {
            ch = startOfWord ? ch.toUpper() : ch.toLower();
            startOfWord = !ch.isLetterOrNumber() && ch != u'\'';
        }
    }
    QTextCursor c(doc());
    c.setPosition(start);
    c.setPosition(end, QTextCursor::KeepAnchor);
    c.insertText(t);
    return selection(start, start + int(t.size()));
}

QVariantMap Document::sortLines(int start, int end)
{
    if (!doc())
        return {};
    const auto [first, last] = blockRange(doc(), start, end);
    if (first == last)
        return selection(start, end);
    QStringList lines = textRange(first.position(), blockEnd(last)).split(u'\n');
    QCollator coll;
    coll.setNumericMode(true);
    std::stable_sort(lines.begin(), lines.end(), [&](const QString &a, const QString &b) { return coll.compare(a, b) < 0; });
    QTextCursor c(doc());
    c.setPosition(first.position());
    c.setPosition(blockEnd(last), QTextCursor::KeepAnchor);
    c.insertText(lines.join(u'\n'));
    return selection(first.position(), first.position() + int(lines.join(u'\n').size()));
}

int Document::trimTrailingSpace()
{
    if (!doc())
        return 0;
    QTextCursor c(doc());
    c.beginEditBlock();
    int n = 0;
    for (QTextBlock b = doc()->firstBlock(); b.isValid(); b = b.next()) {
        const QString t = b.text();
        qsizetype i = t.size();
        while (i > 0 && (t.at(i - 1) == u' ' || t.at(i - 1) == u'\t'))
            --i;
        if (i < t.size()) {
            c.setPosition(b.position() + int(i));
            c.setPosition(b.position() + int(t.size()), QTextCursor::KeepAnchor);
            c.removeSelectedText();
            ++n;
        }
    }
    c.endEditBlock();
    return n;
}
