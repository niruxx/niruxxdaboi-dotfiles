#include "linegutter.h"

#include <QAbstractTextDocumentLayout>
#include <QFontMetricsF>
#include <QPainter>
#include <QQuickTextDocument>
#include <QTextBlock>
#include <QTextDocument>
#include <QTextLayout>

#include <cmath>

LineGutter::LineGutter(QQuickItem *parent)
    : QQuickPaintedItem(parent)
{
    setAntialiasing(true);
    setOpaquePainting(false);
}

QTextDocument *LineGutter::doc() const
{
    return m_quickDoc ? m_quickDoc->textDocument() : nullptr;
}

void LineGutter::setDocument(QQuickTextDocument *quickDoc)
{
    if (m_quickDoc == quickDoc)
        return;
    if (m_doc) {
        m_doc->disconnect(this);
        if (m_doc->documentLayout())
            m_doc->documentLayout()->disconnect(this);
    }
    m_quickDoc = quickDoc;
    m_doc = doc();
    if (m_doc) {
        connect(m_doc, &QTextDocument::blockCountChanged, this, [this] {
            updateWidth();
            update();
        });
        connect(m_doc, &QTextDocument::contentsChanged, this, [this] { update(); });
        // the TextEdit lays text out after it changes: repaint when that's done
        if (auto *layout = m_doc->documentLayout()) {
            connect(layout, &QAbstractTextDocumentLayout::update, this, [this] { update(); });
            connect(layout, &QAbstractTextDocumentLayout::documentSizeChanged, this, [this] { update(); });
        }
    }
    updateWidth();
    update();
    emit documentChanged();
}

void LineGutter::setTextY(qreal y)
{
    if (qFuzzyCompare(y, m_textY))
        return;
    m_textY = y;
    update();
    emit textYChanged();
}

void LineGutter::setCurrentLine(int line)
{
    if (line == m_currentLine)
        return;
    m_currentLine = line;
    update();
    emit currentLineChanged();
}

void LineGutter::setFont(const QFont &font)
{
    if (font == m_font)
        return;
    m_font = font;
    m_digits = 0;
    updateWidth();
    update();
    emit fontChanged();
}

void LineGutter::setColor(const QColor &c)
{
    if (c == m_color)
        return;
    m_color = c;
    update();
    emit colorChanged();
}

void LineGutter::setCurrentColor(const QColor &c)
{
    if (c == m_currentColor)
        return;
    m_currentColor = c;
    update();
    emit colorChanged();
}

void LineGutter::setPadding(qreal p)
{
    if (qFuzzyCompare(p, m_padding))
        return;
    m_padding = p;
    m_digits = 0;
    updateWidth();
    update();
    emit paddingChanged();
}

void LineGutter::updateWidth()
{
    const int lines = doc() ? doc()->blockCount() : 1;
    // at least 2 digits, so the gutter doesn't jump at line 10
    const int digits = std::max(2, int(std::log10(std::max(1, lines))) + 1);
    if (digits == m_digits)
        return;
    m_digits = digits;
    const qreal w = std::ceil(QFontMetricsF(m_font).horizontalAdvance(QString(digits, u'9')) + m_padding * 2);
    if (qFuzzyCompare(w, m_neededWidth))
        return;
    m_neededWidth = w;
    emit neededWidthChanged();
}

void LineGutter::paint(QPainter *p)
{
    QTextDocument *d = doc();
    if (!d)
        return;
    auto *layout = d->documentLayout();
    p->setFont(m_font);
    const QFontMetricsF fm(m_font);
    const qreal top = -m_textY;
    const qreal bottom = top + height();

    // the first block on screen, then down until the view ends
    const int startPos = layout->hitTest(QPointF(0, std::max<qreal>(0, top)), Qt::FuzzyHit);
    QTextBlock b = d->findBlock(std::max(0, startPos));
    if (b.previous().isValid())
        b = b.previous();
    QFont bold = m_font;
    bold.setWeight(QFont::DemiBold);

    for (; b.isValid(); b = b.next()) {
        const QRectF r = layout->blockBoundingRect(b);
        if (r.top() > bottom)
            break;
        if (r.bottom() < top || !b.isVisible())
            continue;
        // baseline of the block's first line, so numbers sit on the text's baseline
        qreal baseline = r.top() + fm.ascent();
        if (QTextLayout *tl = b.layout(); tl && tl->lineCount() > 0) {
            const QTextLine line = tl->lineAt(0);
            baseline = r.top() + line.y() + line.ascent();
        }
        const int number = b.blockNumber() + 1;
        const bool current = number == m_currentLine;
        p->setFont(current ? bold : m_font);
        p->setPen(current ? m_currentColor : m_color);
        const QString s = QString::number(number);
        const qreal w = QFontMetricsF(p->font()).horizontalAdvance(s);
        p->drawText(QPointF(width() - m_padding - w, baseline + m_textY), s);
    }
}

int LineGutter::lineAt(qreal y) const
{
    QTextDocument *d = doc();
    if (!d)
        return 1;
    const int pos = d->documentLayout()->hitTest(QPointF(0, y - m_textY), Qt::FuzzyHit);
    return d->findBlock(std::max(0, pos)).blockNumber() + 1;
}
