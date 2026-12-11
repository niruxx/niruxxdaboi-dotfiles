#pragma once

#include <QQuickAsyncImageProvider>
#include <QThreadPool>

// image://thumb/<percent-encoded path>: thumbnails made off the GUI thread and
// kept in the freedesktop cache (~/.cache/thumbnails), so other file managers
// share them. Images are scaled directly; videos and PDFs use ffmpegthumbnailer
// and pdftoppm when they're installed.
class Thumbnails : public QQuickAsyncImageProvider
{
public:
    Thumbnails();
    QQuickImageResponse *requestImageResponse(const QString &id, const QSize &requestedSize) override;

    static bool canThumbnail(const QString &mime);

private:
    QThreadPool m_pool;
};
