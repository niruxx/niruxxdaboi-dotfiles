#include "highlighter.h"

#include <KSyntaxHighlighting/Format>
#include <KSyntaxHighlighting/Theme>

#include <QColor>

using KSyntaxHighlighting::Theme;

Highlighter::Highlighter(QTextDocument *document)
    : KSyntaxHighlighting::SyntaxHighlighter(document)
{
    // only for the formats' own bold / italic hints; colors are ours
    setTheme(repository().defaultTheme(KSyntaxHighlighting::Repository::DarkTheme));
}

KSyntaxHighlighting::Repository &Highlighter::repository()
{
    static KSyntaxHighlighting::Repository repo;
    return repo;
}

void Highlighter::setColors(const QVariantMap &syntax)
{
    auto fmt = [&](const char *role, bool italic = false, bool bold = false) {
        QTextCharFormat f;
        f.setForeground(QColor(syntax.value(QLatin1String(role)).toString()));
        if (italic)
            f.setFontItalic(true);
        if (bold)
            f.setFontWeight(QFont::DemiBold);
        return f;
    };

    QHash<int, QTextCharFormat> f;
    f[Theme::Keyword] = fmt("keyword");
    f[Theme::ControlFlow] = fmt("control");
    f[Theme::Function] = fmt("function");
    f[Theme::Variable] = fmt("variable");
    f[Theme::Operator] = fmt("operator");
    f[Theme::BuiltIn] = fmt("builtin");
    f[Theme::Extension] = fmt("builtin");
    f[Theme::Preprocessor] = fmt("preprocessor");
    f[Theme::Attribute] = fmt("preprocessor");
    f[Theme::Import] = fmt("preprocessor");
    f[Theme::Char] = fmt("string");
    f[Theme::SpecialChar] = fmt("special");
    f[Theme::String] = fmt("string");
    f[Theme::VerbatimString] = fmt("string");
    f[Theme::SpecialString] = fmt("special");
    f[Theme::DataType] = fmt("type");
    f[Theme::DecVal] = fmt("number");
    f[Theme::BaseN] = fmt("number");
    f[Theme::Float] = fmt("number");
    f[Theme::Constant] = fmt("constant");
    f[Theme::Comment] = fmt("comment", true);
    f[Theme::Documentation] = fmt("comment", true);
    f[Theme::Annotation] = fmt("special", true);
    f[Theme::CommentVar] = fmt("special", true);
    f[Theme::RegionMarker] = fmt("comment", true);
    f[Theme::Information] = fmt("function", false, true);
    f[Theme::Warning] = fmt("warning", false, true);
    f[Theme::Alert] = fmt("error", false, true);
    f[Theme::Error] = fmt("error");
    f[Theme::Others] = fmt("type");

    // Markdown and friends mark headings and emphasis only through the theme
    m_formats = f;
    rehighlight();
}

void Highlighter::applyFormat(int offset, int length, const KSyntaxHighlighting::Format &format)
{
    if (length == 0 || format.isDefaultTextStyle(theme()))
        return;
    const auto it = m_formats.constFind(format.textStyle());
    if (it == m_formats.constEnd())
        return;
    QTextCharFormat f = *it;
    // keep a definition's own emphasis (Markdown headings, bold, italic)
    if (format.isBold(theme()) && !f.hasProperty(QTextFormat::FontWeight))
        f.setFontWeight(QFont::DemiBold);
    if (format.isItalic(theme()))
        f.setFontItalic(true);
    if (format.isUnderline(theme()))
        f.setFontUnderline(true);
    if (format.isStrikeThrough(theme()))
        f.setFontStrikeOut(true);
    setFormat(offset, length, f);
}
