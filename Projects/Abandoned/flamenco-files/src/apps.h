#pragma once

#include <QObject>
#include <QQuickImageProvider>
#include <QVariantList>

struct DesktopApp
{
    QString id;
    QString name;
    QString icon;
    QString exec;
    QStringList mimeTypes;
    bool terminal = false;
};

// Installed applications (.desktop files) for "Open with", and the default
// app per file type (mimeapps.list).
class Apps : public QObject
{
    Q_OBJECT

public:
    explicit Apps(QObject *parent = nullptr);

    // [{ id, name, icon, isDefault }] for a file type, the default first
    Q_INVOKABLE QVariantList appsFor(const QString &mime);
    Q_INVOKABLE QVariantList allApps();
    Q_INVOKABLE QString defaultFor(const QString &mime);
    Q_INVOKABLE bool launch(const QString &id, const QStringList &paths);
    Q_INVOKABLE void setDefault(const QString &id, const QString &mime);

signals:
    void failed(const QString &message);

private:
    void scan();
    QHash<QString, DesktopApp> m_apps;
    qint64 m_scannedAt = 0;
};

// image://appicon/<name>: an icon from the icon theme (or a file path)
class AppIconProvider : public QQuickImageProvider
{
public:
    AppIconProvider();
    QPixmap requestPixmap(const QString &id, QSize *size, const QSize &requestedSize) override;
};
