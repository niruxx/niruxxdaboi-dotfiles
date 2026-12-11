#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QTimer>
#include <QSet>
#include <QVariantMap>

class QProcess;

// Bridge to Flamenco Shell's appearance: reads ~/.config/flamenco/settings.json
// and the shell's palettes, follows both live, and resolves the active palette
// (named scheme, colors from the wallpaper via matugen, accent override).
// Theme.qml turns this into design tokens, the same way the shell's Theme does.
class ShellTheme : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantMap appearance READ appearance NOTIFY changed)
    Q_PROPERTY(QVariantMap general READ general NOTIFY changed)
    Q_PROPERTY(QVariantMap palette READ palette NOTIFY paletteChanged)
    // syntax colors: the shell's terminal / VS Code export (ansi_palette in bin/flamenco)
    Q_PROPERTY(QVariantMap syntax READ syntax NOTIFY paletteChanged)
    Q_PROPERTY(QString paletteName READ paletteName NOTIFY changed)
    Q_PROPERTY(bool dark READ dark NOTIFY changed)
    Q_PROPERTY(QString shellDir READ shellDir CONSTANT)
    Q_PROPERTY(bool shellInstalled READ shellInstalled CONSTANT)
    Q_PROPERTY(QString iconFamily READ iconFamily CONSTANT)
    Q_PROPERTY(QStringList paletteNames READ paletteNames NOTIFY palettesChanged)
    // the desktop (XDG_CURRENT_DESKTOP), and whether it's a tiling compositor that
    // draws window corners and borders itself (niri, Hyprland, sway…)
    Q_PROPERTY(QString desktop READ desktop CONSTANT)
    Q_PROPERTY(bool tiling READ tiling CONSTANT)
    // no shell settings: light / dark follows the desktop (KDE, GNOME…)
    Q_PROPERTY(bool followsSystem READ followsSystem NOTIFY changed)

public:
    explicit ShellTheme(QObject *parent = nullptr);

    QVariantMap appearance() const { return m_appearance; }
    QVariantMap general() const { return m_general; }
    QVariantMap palette() const { return m_palette; }
    QVariantMap syntax() const { return m_syntax; }
    QString paletteName() const;
    bool dark() const;
    QString shellDir() const { return m_shellDir; }
    bool shellInstalled() const { return !m_shellDir.isEmpty(); }
    QString iconFamily() const { return m_iconFamily; }
    bool followsSystem() const { return m_followsSystem; }
    QStringList paletteNames() const { return m_schemes.keys(); }

    QString settingsPath() const;
    QString desktop() const;
    bool tiling() const;

    // the character for a Material Symbol (by codepoint, from the embedded font)
    Q_INVOKABLE QString glyph(const QString &name) const;

    // hand off to the shell, so the whole desktop changes with it
    Q_INVOKABLE void setShellMode(const QString &mode); // dark | light | toggle
    Q_INVOKABLE void openShellSettings(const QString &page = QStringLiteral("appearance"));

signals:
    void changed();
    void paletteChanged();
    void palettesChanged();

private:
    void reloadSettings();
    void reloadPalettes();
    void resolvePalette();
    void runMatugen(const QString &image, bool withIndex = true);
    void watch();

    void loadFonts();

    QString m_shellDir;
    QString m_iconFamily;
    bool m_followsSystem = false;
    void applySystemScheme();
    QHash<QString, QString> m_glyphs;
    mutable QSet<QString> m_missing;
    QVariantMap m_appearance;
    QVariantMap m_general;
    QVariantMap m_wallpaper;
    QVariantMap m_schemes;
    QVariantMap m_palette;
    QVariantMap m_syntax;

    // colors from the wallpaper (matugen), for the image they were made from
    QString m_genImage;
    QVariantMap m_genDark;
    QVariantMap m_genLight;
    QProcess *m_matugen = nullptr;

    QFileSystemWatcher m_watcher;
    QTimer m_debounce;
};
