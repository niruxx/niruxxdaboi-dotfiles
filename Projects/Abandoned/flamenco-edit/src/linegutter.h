#pragma once

#include <QColor>
#include <QFont>
#include <QPointer>
#include <QQuickPaintedItem>

#include <QQuickTextDocument>
class QTextDocument;

// Line numbers beside a TextEdit, read from its own layout, so they line up with
// wrapped lines and follow scrolling without a delegate per line.
class LineGutter : public QQuickPaintedItem
{
    Q_OBJECT
    Q_PROPERTY(QQuickTextDocument *document READ document WRITE setDocument NOTIFY documentChanged)
    // the TextEdit's top in gutter coordinates (moves as the view scrolls)
    Q_PROPERTY(qreal textY READ textY WRITE setTextY NOTIFY textYChanged)
    Q_PROPERTY(int currentLine READ currentLine WRITE setCurrentLine NOTIFY currentLineChanged)
    Q_PROPERTY(QFont font READ font WRITE setFont NOTIFY fontChanged)
    Q_PROPERTY(QColor color READ color WRITE setColor NOTIFY colorChanged)
    Q_PROPERTY(QColor currentColor READ currentColor WRITE setCurrentColor NOTIFY colorChanged)
    Q_PROPERTY(qreal padding READ padding WRITE setPadding NOTIFY paddingChanged)
    // width that fits the biggest line number
    Q_PROPERTY(qreal neededWidth READ neededWidth NOTIFY neededWidthChanged)

public:
    explicit LineGutter(QQuickItem *parent = nullptr);

    QQuickTextDocument *document() const { return m_quickDoc; }
    void setDocument(QQuickTextDocument *doc);
    qreal textY() const { return m_textY; }
    void setTextY(qreal y);
    int currentLine() const { return m_currentLine; }
    void setCurrentLine(int line);
    QFont font() const { return m_font; }
    void setFont(const QFont &font);
    QColor color() const { return m_color; }
    void setColor(const QColor &c);
    QColor currentColor() const { return m_currentColor; }
    void setCurrentColor(const QColor &c);
    qreal padding() const { return m_padding; }
    void setPadding(qreal p);
    qreal neededWidth() const { return m_neededWidth; }

    void paint(QPainter *painter) override;

    // the line (1-based) at a y in gutter coordinates, for clicks
    Q_INVOKABLE int lineAt(qreal y) const;

signals:
    void documentChanged();
    void textYChanged();
    void currentLineChanged();
    void fontChanged();
    void colorChanged();
    void paddingChanged();
    void neededWidthChanged();

private:
    QTextDocument *doc() const;
    void updateWidth();

    QPointer<QQuickTextDocument> m_quickDoc;
    QPointer<QTextDocument> m_doc;
    qreal m_textY = 0;
    int m_currentLine = 1;
    QFont m_font;
    QColor m_color;
    QColor m_currentColor;
    qreal m_padding = 12;
    qreal m_neededWidth = 0;
    int m_digits = 0;
};
