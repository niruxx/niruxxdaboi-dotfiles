#include "thumbnails.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFileInfo>
#include <QImageReader>
#include <QImageWriter>
#include <QMimeDatabase>
#include <QMutex>
#include <QPainter>
#include <QPainterPath>
#include <QProcess>
#include <QRunnable>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QUrl>

namespace {

constexpr qint64 kMaxImageBytes = 200ll * 1024 * 1024;

bool hasTool(const char *name)
{
    static QHash<QString, bool> cache;
    static QMutex lock;
    QMutexLocker l(&lock);
    const QString n = QString::fromLatin1(name);
    auto it = cache.find(n);
    if (it == cache.end())
        it = cache.insert(n, !QStandardPaths::findExecutable(n).isEmpty());
    return *it;
}

QString cacheRoot()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + QStringLiteral("/thumbnails");
}

QImage scaled(const QImage &img, int px)
{
    if (img.isNull() || (img.width() <= px && img.height() <= px))
        return img;
    return img.scaled(px, px, Qt::KeepAspectRatio, Qt::SmoothTransformation);
}

// rounded corners baked in, so the UI needs no shader to clip them
QImage rounded(const QImage &src, double fraction)
{
    if (src.isNull() || fraction <= 0)
        return src;
    QImage out(src.size(), QImage::Format_ARGB32_Premultiplied);
    out.fill(Qt::transparent);
    QPainter p(&out);
    p.setRenderHint(QPainter::Antialiasing);
    const double r = qMin(src.width(), src.height()) * fraction;
    QPainterPath path;
    path.addRoundedRect(QRectF(0, 0, src.width(), src.height()), r, r);
    p.setClipPath(path);
    p.drawImage(0, 0, src);
    return out;
}

QImage generate(const QString &path, const QString &mime, int px)
{
    if (mime.startsWith(u"image/")) {
        if (QFileInfo(path).size() > kMaxImageBytes)
            return {};
        QImageReader r(path);
        r.setAutoTransform(true);
        const QSize s = r.size();
        if (s.isValid() && (s.width() > px || s.height() > px))
            r.setScaledSize(s.scaled(px, px, Qt::KeepAspectRatio));
        return r.read();
    }

    QTemporaryDir tmp;
    if (!tmp.isValid())
        return {};
    const QString out = tmp.filePath(QStringLiteral("t.png"));
    QProcess p;
    if (mime.startsWith(u"video/") && hasTool("ffmpegthumbnailer")) {
        p.start(QStringLiteral("ffmpegthumbnailer"), {"-i", path, "-o", out, "-s", QString::number(px), "-c", "png"});
    } else if (mime == u"application/pdf" && hasTool("pdftoppm")) {
        p.start(QStringLiteral("pdftoppm"), {"-png", "-singlefile", "-scale-to", QString::number(px), "-f", "1", "-l", "1", path, tmp.filePath(QStringLiteral("t"))});
    } else {
        return {};
    }
    if (!p.waitForFinished(15000)) {
        p.kill();
        return {};
    }
    return scaled(QImage(out), px);
}

class Response : public QQuickImageResponse, public QRunnable
{
public:
    Response(QString path, QSize requested, double radius)
        : m_path(std::move(path))
        , m_requested(requested)
        , m_radius(radius)
    {
        setAutoDelete(false);
    }

    QQuickTextureFactory *textureFactory() const override
    {
        return QQuickTextureFactory::textureFactoryForImage(m_image);
    }

    QString errorString() const override { return m_error; }

    void run() override
    {
        m_image = rounded(load(), m_radius);
        if (m_image.isNull())
            m_error = QStringLiteral("no thumbnail");
        emit finished();
    }

private:
    QImage load()
    {
        const QFileInfo fi(m_path);
        if (!fi.isFile())
            return {};
        const int want = qMax(m_requested.width(), m_requested.height());
        const QString bucket = want <= 128 ? QStringLiteral("normal") : want <= 256 ? QStringLiteral("large") : QStringLiteral("x-large");
        const int px = bucket == u"normal" ? 128 : bucket == u"large" ? 256 : 512;

        const QByteArray uri = QUrl::fromLocalFile(fi.absoluteFilePath()).toEncoded();
        const QString hash = QString::fromLatin1(QCryptographicHash::hash(uri, QCryptographicHash::Md5).toHex());
        const QString mtime = QString::number(fi.lastModified().toSecsSinceEpoch());
        const QString cached = cacheRoot() + u'/' + bucket + u'/' + hash + QStringLiteral(".png");
        const bool inCache = fi.absoluteFilePath().startsWith(cacheRoot());

        if (!inCache) {
            QImageReader r(cached);
            if (r.canRead() && r.text(QStringLiteral("Thumb::MTime")) == mtime) {
                QImage img = r.read();
                if (!img.isNull())
                    return scaled(img, want > 0 ? want : px);
            }
        }

        QMimeDatabase db;
        QImage img = generate(m_path, db.mimeTypeForFile(fi).name(), px);
        if (img.isNull())
            return {};

        // the spec: PNG named after the URI's md5, with the source's URI and mtime inside
        if (!inCache) {
            QDir().mkpath(QFileInfo(cached).absolutePath());
            QSaveFile f(cached);
            if (f.open(QIODevice::WriteOnly)) {
                QImageWriter w(&f, "png");
                w.setText(QStringLiteral("Thumb::URI"), QString::fromLatin1(uri));
                w.setText(QStringLiteral("Thumb::MTime"), mtime);
                w.setText(QStringLiteral("Software"), QStringLiteral("Flamenco Files"));
                if (w.write(img))
                    f.commit();
            }
        }
        return scaled(img, want > 0 ? want : px);
    }

    QString m_path;
    QSize m_requested;
    double m_radius = 0;
    QImage m_image;
    QString m_error;
};

} // namespace

Thumbnails::Thumbnails()
{
    m_pool.setMaxThreadCount(qMax(2, QThread::idealThreadCount() / 2));
}

QQuickImageResponse *Thumbnails::requestImageResponse(const QString &id, const QSize &requestedSize)
{
    // <percent-encoded path>[?r=<corner radius as a fraction of the short side>]
    QString encoded = id;
    double radius = 0;
    const qsizetype q = id.lastIndexOf(QStringLiteral("?r="));
    if (q >= 0) {
        radius = id.mid(q + 3).toDouble();
        encoded = id.left(q);
    }
    auto *r = new Response(QUrl::fromPercentEncoding(encoded.toUtf8()), requestedSize, radius);
    m_pool.start(r);
    return r;
}

bool Thumbnails::canThumbnail(const QString &mime)
{
    static const QSet<QString> imageMimes = [] {
        QSet<QString> s;
        for (const QByteArray &m : QImageReader::supportedMimeTypes())
            s.insert(QString::fromLatin1(m));
        return s;
    }();
    if (imageMimes.contains(mime))
        return true;
    if (mime.startsWith(u"video/"))
        return hasTool("ffmpegthumbnailer");
    if (mime == u"application/pdf")
        return hasTool("pdftoppm");
    return false;
}
