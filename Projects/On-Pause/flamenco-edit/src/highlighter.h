#pragma once

#include <KSyntaxHighlighting/Definition>
#include <KSyntaxHighlighting/Repository>
#include <KSyntaxHighlighting/SyntaxHighlighter>

#include <QHash>
#include <QTextCharFormat>
#include <QVariantMap>

// KSyntaxHighlighting tells what each piece of text is (keyword, string,
// comment…); the colors come from the shell's palette (ShellTheme::syntax), not
// from a KDE theme, so code looks the way the shell themes terminals and VS Code.
class Highlighter : public KSyntaxHighlighting::SyntaxHighlighter
{
public:
    explicit Highlighter(QTextDocument *document);

    void setColors(const QVariantMap &syntax);

    // one shared list of the 300+ syntax definitions
    static KSyntaxHighlighting::Repository &repository();

protected:
    void applyFormat(int offset, int length, const KSyntaxHighlighting::Format &format) override;

private:
    QHash<int, QTextCharFormat> m_formats; // by KSyntaxHighlighting::Theme::TextStyle
};
