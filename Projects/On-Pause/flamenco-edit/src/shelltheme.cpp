#include "shelltheme.h"

#include <QColor>
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFontDatabase>
#include <QGuiApplication>
#include <QStyleHints>
#include <QJSEngine>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QUrl>

#include <algorithm>
#include <cmath>

namespace {

QString configHome()
{
    const QString x = qEnvironmentVariable("XDG_CONFIG_HOME");
    return x.isEmpty() ? QDir::homePath() + QStringLiteral("/.config") : x;
}

QString expandHome(QString p)
{
    if (p == QLatin1String("~") || p.startsWith(QLatin1String("~/")))
        p.replace(0, 1, QDir::homePath());
    return p;
}

// The shell's defaults (Commons/Settings.qml), for keys a settings file lacks.
QVariantMap appearanceDefaults()
{
    return {
        {"palette", "flamenco"},
        {"mode", "dark"},
        {"roundness", 1.0},
        {"panelOpacity", 0.94},
        {"animSpeed", 1.0},
        {"motionStyle", "expressive"},
        {"ripple", true},
        {"hoverZoom", true},
        {"uiScale", 1.0},
        {"fontFamily", "Google Sans Flex"},
        {"monoFamily", "Google Sans Code"},
        {"iconStyle", "filled"},
        {"iconWeight", 500},
        {"shadows", true},
        {"accentOverride", ""},
    };
}

QVariantMap merged(QVariantMap base, const QVariantMap &over)
{
    for (auto it = over.cbegin(); it != over.cend(); ++it)
        base.insert(it.key(), it.value());
    return base;
}

// The object literal assigned to `property var <name>: ( … )` in a QML file.
QString qmlLiteral(const QString &text, const QString &name)
{
    const QRegularExpression re(QStringLiteral("property var %1:\\s*\\(").arg(name));
    const auto m = re.match(text);
    if (!m.hasMatch())
        return {};
    const qsizetype start = m.capturedEnd() - 1;
    int depth = 0;
    bool inString = false;
    for (qsizetype i = start; i < text.size(); ++i) {
        const QChar c = text.at(i);
        if (c == u'"')
            inString = !inString;
        if (inString)
            continue;
        if (c == u'(')
            ++depth;
        else if (c == u')' && --depth == 0)
            return text.mid(start, i - start + 1);
    }
    return {};
}

// matugen's JSON differs between versions: colors.dark.primary (2.x) or
// colors.primary.dark / .default, as a string or { color } (3.x and later).
QString matugenRole(const QJsonObject &colors, const QString &mode, const QString &name)
{
    auto pick = [](const QJsonValue &v) -> QString {
        if (v.isString())
            return v.toString();
        if (v.isObject())
            return v.toObject().value(QStringLiteral("color")).toString();
        return {};
    };
    QString v = pick(colors.value(mode).toObject().value(name));
    if (v.isEmpty())
        v = pick(colors.value(name).toObject().value(mode));
    if (v.isEmpty())
        v = pick(colors.value(name).toObject().value(QStringLiteral("default")));
    return v;
}

QColor mixed(const QColor &a, const QColor &b, double t)
{
    return QColor::fromRgbF(a.redF() * (1 - t) + b.redF() * t, a.greenF() * (1 - t) + b.greenF() * t, a.blueF() * (1 - t) + b.blueF() * t);
}

QColor shaded(const QColor &c, double amount)
{
    return amount >= 0 ? mixed(c, Qt::white, amount) : mixed(c, Qt::black, -amount);
}

// Syntax colors, the same way the shell themes terminals and VS Code
// (ansi_palette and the VS Code tokenColors in bin/flamenco): red, green and
// yellow from the palette's error / success / warning, blue, magenta and cyan
// nudged towards the accent's hue. Keys are syntax roles, not ANSI names.
QVariantMap syntaxPalette(const QVariantMap &p, bool dark)
{
    auto c = [&](const char *role) { return QColor(p.value(QLatin1String(role)).toString()); };
    const QColor accent = c("accent");
    const double ah = std::max(0.0, double(accent.hslHueF()));
    const double sat = std::clamp(double(accent.hslSaturationF()), 0.45, 0.8);
    const double light = dark ? 0.68 : 0.40;
    auto hue = [&](double deg) {
        const double d = std::fmod(ah * 360 - deg + 540, 360) - 180; // shortest way to the accent's hue
        return QColor::fromHslF(std::fmod(deg + d * 0.15 + 360, 360) / 360, sat, light);
    };
    const QColor blue = hue(215), magenta = hue(300), cyan = hue(185);
    auto name = [](const QColor &q) { return QVariant(q.name()); };
    return {
        {"text", name(c("text"))},
        {"comment", name(c("textDim"))},
        {"keyword", name(accent)},
        {"control", name(accent)},
        {"string", name(c("success"))},
        {"number", name(c("warning"))},
        {"constant", name(c("warning"))},
        {"function", name(blue)},
        {"type", name(cyan)},
        {"variable", name(magenta)},
        {"builtin", name(c("accent2"))},
        {"preprocessor", name(c("accent3"))},
        {"special", name(shaded(c("accent3"), dark ? 0.12 : -0.12))},
        {"operator", name(mixed(c("text"), accent, 0.35))},
        {"error", name(c("error"))},
        {"warning", name(c("warning"))},
        {"selection", name(mixed(c("bg"), accent, 0.35))},
    };
}

} // namespace

ShellTheme::ShellTheme(QObject *parent)
    : QObject(parent)
{
    const QStringList candidates{
        qEnvironmentVariable("FLAMENCO_SHELL_DIR"),
        QDir::homePath() + QStringLiteral("/.local/share/flamenco-shell/shell"),
        QStringLiteral("/usr/share/flamenco-shell/shell"),
    };
    for (const QString &c : candidates) {
        if (!c.isEmpty() && QFileInfo::exists(c + QStringLiteral("/Commons/Theme.qml"))) {
            m_shellDir = QDir(c).absolutePath();
            break;
        }
    }

    loadFonts();
    m_appearance = appearanceDefaults();
    connect(QGuiApplication::styleHints(), &QStyleHints::colorSchemeChanged, this, [this] {
        if (m_followsSystem)
            applySystemScheme();
    });
    m_general = {{"terminal", "kitty"}, {"use24h", true}};

    m_debounce.setSingleShot(true);
    m_debounce.setInterval(120);
    connect(&m_debounce, &QTimer::timeout, this, [this] {
        reloadPalettes();
        reloadSettings();
        watch();
    });
    // the shell writes its settings atomically (new file + rename), so watch the
    // folder too, or the watch would go with the replaced file
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, &m_debounce, qOverload<>(&QTimer::start));
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, &m_debounce, qOverload<>(&QTimer::start));

    reloadPalettes();
    reloadSettings();
    watch();
}

QString ShellTheme::settingsPath() const
{
    return configHome() + QStringLiteral("/flamenco/settings.json");
}

QString ShellTheme::paletteName() const
{
    return m_appearance.value(QStringLiteral("palette")).toString();
}

bool ShellTheme::dark() const
{
    return m_appearance.value(QStringLiteral("mode")).toString() != QLatin1String("light");
}

// Material Symbols, Google Sans Flex and Google Sans Code are compiled in
// (tools/subset-fonts.py), so the UI looks the same on any desktop.
void ShellTheme::loadFonts()
{
    const int icons = QFontDatabase::addApplicationFont(QStringLiteral(":/data/fonts/MaterialSymbolsRounded.ttf"));
    m_iconFamily = QFontDatabase::applicationFontFamilies(icons).value(0, QStringLiteral("Material Symbols Rounded"));
    QFontDatabase::addApplicationFont(QStringLiteral(":/data/fonts/GoogleSansFlex.ttf"));
    QFontDatabase::addApplicationFont(QStringLiteral(":/data/fonts/GoogleSansCode.ttf"));

    QFile f(QStringLiteral(":/data/icons.json"));
    if (f.open(QIODevice::ReadOnly)) {
        const QJsonObject map = QJsonDocument::fromJson(f.readAll()).object();
        for (auto it = map.constBegin(); it != map.constEnd(); ++it)
            m_glyphs.insert(it.key(), QString(QChar::fromUcs4(char32_t(it.value().toInt()))));
    }
}

QString ShellTheme::glyph(const QString &name) const
{
    if (name.isEmpty())
        return {};
    const auto it = m_glyphs.constFind(name);
    if (it != m_glyphs.constEnd())
        return *it;
    if (!m_missing.contains(name)) {
        m_missing.insert(name);
        qWarning("flamenco-edit: icon not in the bundled font: %s (run tools/subset-fonts.py)", qPrintable(name));
    }
    return {};
}

void ShellTheme::watch()
{
    const QString file = settingsPath();
    const QString dir = QFileInfo(file).absolutePath();
    if (QFileInfo::exists(dir) && !m_watcher.directories().contains(dir))
        m_watcher.addPath(dir);
    if (QFileInfo::exists(file) && !m_watcher.files().contains(file))
        m_watcher.addPath(file);
    if (!m_shellDir.isEmpty()) {
        const QString pal = m_shellDir + QStringLiteral("/Commons/Palettes.qml");
        if (!m_watcher.files().contains(pal))
            m_watcher.addPath(pal);
    }
}

void ShellTheme::applySystemScheme()
{
    const bool wasFollowing = m_followsSystem;
    m_followsSystem = true;
    const auto scheme = QGuiApplication::styleHints()->colorScheme();
    const QString mode = scheme == Qt::ColorScheme::Light ? QStringLiteral("light") : QStringLiteral("dark");
    if (wasFollowing && m_appearance.value(QStringLiteral("mode")) == mode)
        return;
    m_appearance.insert(QStringLiteral("mode"), mode);
    emit changed();
    resolvePalette();
}

void ShellTheme::reloadSettings()
{
    QFile f(settingsPath());
    if (!f.open(QIODevice::ReadOnly)) {
        // no Flamenco Shell settings: take light / dark from the desktop
        applySystemScheme();
        return;
    }
    m_followsSystem = false;
    QJsonParseError err;
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll(), &err);
    // mid-write: keep what we have, the next change event brings the rest
    if (err.error != QJsonParseError::NoError || !doc.isObject())
        return;
    const QVariantMap all = doc.object().toVariantMap();

    const QVariantMap appearance = merged(appearanceDefaults(), all.value(QStringLiteral("appearance")).toMap());
    const QVariantMap general = merged(m_general, all.value(QStringLiteral("general")).toMap());
    const QVariantMap wallpaper = all.value(QStringLiteral("wallpaper")).toMap();
    if (appearance == m_appearance && general == m_general && wallpaper == m_wallpaper)
        return;
    m_appearance = appearance;
    m_general = general;
    m_wallpaper = wallpaper;
    emit changed();
    resolvePalette();
}

void ShellTheme::reloadPalettes()
{
    QVariantMap schemes;
    // the installed shell's own list first, so new palettes show up without a rebuild
    if (!m_shellDir.isEmpty()) {
        QFile f(m_shellDir + QStringLiteral("/Commons/Palettes.qml"));
        if (f.open(QIODevice::ReadOnly)) {
            const QString lit = qmlLiteral(QString::fromUtf8(f.readAll()), QStringLiteral("schemes"));
            if (!lit.isEmpty()) {
                QJSEngine js;
                const QJSValue v = js.evaluate(lit);
                if (!v.isError())
                    schemes = v.toVariant().toMap();
            }
        }
    }
    if (schemes.isEmpty()) {
        QFile f(QStringLiteral(":/data/palettes.json"));
        if (f.open(QIODevice::ReadOnly))
            schemes = QJsonDocument::fromJson(f.readAll()).object().value(QStringLiteral("schemes")).toObject().toVariantMap();
    }
    if (schemes == m_schemes)
        return;
    m_schemes = schemes;
    emit palettesChanged();
    resolvePalette();
}

void ShellTheme::resolvePalette()
{
    const bool isDark = dark();
    const QString mode = isDark ? QStringLiteral("dark") : QStringLiteral("light");
    QVariantMap p;

    if (paletteName() == QLatin1String("wallpaper")) {
        const QString image = expandHome(m_wallpaper.value(QStringLiteral("current")).toString());
        if (!image.isEmpty() && image != m_genImage)
            runMatugen(image);
        if (!m_genDark.isEmpty())
            p = isDark ? m_genDark : m_genLight;
    }
    if (p.isEmpty()) {
        const QVariantMap s = m_schemes.value(paletteName(), m_schemes.value(QStringLiteral("flamenco"))).toMap();
        p = s.value(mode).toMap();
    }

    // Appearance → Accent color
    const QString accent = m_appearance.value(QStringLiteral("accentOverride")).toString();
    static const QRegularExpression hex(QStringLiteral("^#[0-9a-fA-F]{6}$"));
    if (hex.match(accent).hasMatch()) {
        const QColor q(accent);
        const double lum = 0.2126 * q.redF() + 0.7152 * q.greenF() + 0.0722 * q.blueF();
        p.insert(QStringLiteral("accent"), accent);
        p.insert(QStringLiteral("onAccent"), lum > 0.55 ? QStringLiteral("#161616") : QStringLiteral("#ffffff"));
    }

    if (p == m_palette)
        return;
    m_palette = p;
    m_syntax = syntaxPalette(p, isDark);
    emit paletteChanged();
}

void ShellTheme::runMatugen(const QString &image, bool withIndex)
{
    if (QStandardPaths::findExecutable(QStringLiteral("matugen")).isEmpty() || !QFileInfo::exists(image))
        return;
    m_genImage = image;
    if (m_matugen) {
        m_matugen->disconnect(this);
        m_matugen->kill();
        m_matugen->deleteLater();
    }

    auto *proc = new QProcess(this);
    m_matugen = proc;
    QStringList args{QStringLiteral("image"), image, QStringLiteral("--json"), QStringLiteral("hex"), QStringLiteral("--dry-run")};
    // matugen 3+ asks which color to use when it finds several; 2.x doesn't know the flag
    if (withIndex)
        args << QStringLiteral("--source-color-index") << QStringLiteral("0");

    connect(proc, &QProcess::finished, this, [this, proc, image, withIndex](int code) {
        proc->deleteLater();
        m_matugen = nullptr;
        if (code != 0) {
            if (withIndex)
                runMatugen(image, false);
            return;
        }
        const QJsonObject colors = QJsonDocument::fromJson(proc->readAllStandardOutput()).object().value(QStringLiteral("colors")).toObject();
        auto build = [&](const QString &mode) {
            QVariantMap out;
            if (matugenRole(colors, mode, QStringLiteral("primary")).isEmpty())
                return out;
            const QVariantMap fb = m_schemes.value(QStringLiteral("flamenco")).toMap().value(mode).toMap();
            static const QList<QPair<QString, QString>> roles{
                {"bg", "surface"}, {"surface", "surface_container"}, {"surfaceHigh", "surface_container_high"},
                {"surfaceHighest", "surface_container_highest"}, {"border", "outline_variant"}, {"text", "on_surface"},
                {"textDim", "on_surface_variant"}, {"accent", "primary"}, {"onAccent", "on_primary"},
                {"accent2", "secondary"}, {"accent3", "tertiary"}, {"error", "error"}, {"warning", "tertiary"},
            };
            for (const auto &[ours, theirs] : roles) {
                const QString v = matugenRole(colors, mode, theirs);
                out.insert(ours, v.isEmpty() ? fb.value(ours) : QVariant(v));
            }
            out.insert(QStringLiteral("success"), fb.value(QStringLiteral("success")));
            return out;
        };
        const QVariantMap d = build(QStringLiteral("dark"));
        const QVariantMap l = build(QStringLiteral("light"));
        if (!d.isEmpty() && !l.isEmpty()) {
            m_genDark = d;
            m_genLight = l;
            resolvePalette();
        }
    });
    proc->start(QStringLiteral("matugen"), args);
}

void ShellTheme::setShellMode(const QString &mode)
{
    QProcess::startDetached(QStringLiteral("flamenco"), {QStringLiteral("theme"), mode});
}

void ShellTheme::openShellSettings(const QString &page)
{
    QProcess::startDetached(QStringLiteral("flamenco"), {QStringLiteral("settings"), page});
}

QString ShellTheme::desktop() const
{
    return qEnvironmentVariable("XDG_CURRENT_DESKTOP");
}

bool ShellTheme::tiling() const
{
    static const QStringList tilers{"niri", "hyprland", "sway", "river", "wayfire", "i3", "labwc", "mango", "qtile"};
    const QStringList parts = desktop().toLower().split(u':', Qt::SkipEmptyParts);
    for (const QString &p : parts)
        if (tilers.contains(p))
            return true;
    return false;
}
