pragma Singleton

import QtQuick
import Flamenco.Backend

// Design tokens: colors, shape, type, motion. A port of Flamenco Shell's
// Commons/Theme.qml, fed by the shell's own settings (ShellTheme), so the file
// manager changes with the shell: palette, light / dark, accent, roundness,
// fonts, icon style and motion.
QtObject {
    id: root

    readonly property var a: Shell.appearance
    readonly property bool dark: Shell.dark
    readonly property var palette: Shell.palette

    // ── Colors ──
    // palette switches cross-fade, like the shell: `t` runs 0 → 1 from the old palette
    readonly property var roles: ["bg", "surface", "surfaceHigh", "surfaceHighest", "border", "text", "textDim", "accent", "onAccent", "accent2", "accent3", "error", "warning", "success"]
    property var from: palette
    property real t: 1

    onPaletteChanged: {
        const snap = {};
        for (const r of roles)
            snap[r] = String(root[r === "onAccent" ? "textOnAccent" : r]);
        from = snap;
        t = 0;
        fade.restart();
    }

    property NumberAnimation fade: NumberAnimation {
        target: root
        property: "t"
        from: 0
        to: 1
        duration: root.durXl
        easing.type: Easing.OutCubic
    }

    function role(r) {
        const now = palette[r] ?? "#ff00ff";
        return t >= 1 ? Qt.color(now) : mix(Qt.color(from[r] ?? now), Qt.color(now), t);
    }

    readonly property color bg: role("bg")
    readonly property color surface: role("surface")
    readonly property color surfaceHigh: role("surfaceHigh")
    readonly property color surfaceHighest: role("surfaceHighest")
    readonly property color border: role("border")
    readonly property color text: role("text")
    readonly property color textDim: role("textDim")
    readonly property color accent: role("accent")
    // not "onAccent": a property named on + Capital is read as a signal handler in QML
    // and silently stays black
    readonly property color textOnAccent: role("onAccent")
    readonly property color accent2: role("accent2")
    readonly property color accent3: role("accent3")
    readonly property color error: role("error")
    readonly property color warning: role("warning")
    readonly property color success: role("success")
    readonly property color shadow: "#000000"

    // M3 containers, derived from the shell's roles
    readonly property color accentContainer: mix(surfaceHigh, accent, dark ? 0.26 : 0.18)
    readonly property color textOnAccentContainer: dark ? Qt.lighter(accent, 1.25) : Qt.darker(accent, 1.35)
    readonly property color inverseSurface: text
    readonly property color inverseText: bg

    function alpha(c, value) {
        return Qt.rgba(c.r, c.g, c.b, value);
    }

    function mix(c1, c2, t) {
        return Qt.rgba(c1.r * (1 - t) + c2.r * t, c1.g * (1 - t) + c2.g * t, c1.b * (1 - t) + c2.b * t, c1.a * (1 - t) + c2.a * t);
    }

    // ── Shape ──
    readonly property real round: Math.max(0, a.roundness ?? 1)
    readonly property int rXs: Math.round(6 * round)
    readonly property int rSm: Math.round(10 * round)
    readonly property int rMd: Math.round(16 * round)
    readonly property int rLg: Math.round(22 * round)
    readonly property int rXl: Math.round(30 * round)

    readonly property int gap: 8
    readonly property int sp1: 4
    readonly property int sp2: 8
    readonly property int sp3: 12
    readonly property int sp4: 16
    readonly property int sp5: 24
    readonly property int sp6: 32

    // ── Type ──
    readonly property real scale: (a.uiScale ?? 1) > 0 ? a.uiScale : 1
    readonly property string fontFamily: a.fontFamily || "Google Sans Flex"
    readonly property string monoFamily: a.monoFamily || "Google Sans Code"
    // Material Symbols and Google Sans are compiled into the app (ShellTheme::loadFonts)
    readonly property string iconFont: Shell.iconFamily

    readonly property real iconFill: a.iconStyle === "outlined" ? 0 : 1
    readonly property int iconWeight: (a.iconWeight ?? 0) > 0 ? a.iconWeight : 500
    readonly property int fsXs: Math.round(11 * scale)
    readonly property int fsSm: Math.round(12 * scale)
    readonly property int fsMd: Math.round(14 * scale)
    readonly property int fsLg: Math.round(16 * scale)
    readonly property int fsXl: Math.round(20 * scale)
    readonly property int fsXxl: Math.round(28 * scale)
    readonly property int iconSize: Math.round(20 * scale)

    // ── Motion ──
    readonly property real speed: a.animSpeed ?? 1
    readonly property string motion: ["expressive", "smooth", "snappy", "minimal"].includes(a.motionStyle) ? a.motionStyle : "expressive"
    readonly property real styleFactor: motion === "snappy" ? 0.7 : motion === "minimal" ? 0.85 : 1
    function dur(ms) {
        return speed <= 0 ? 0 : Math.round(ms * styleFactor / speed);
    }
    readonly property bool hoverZoom: a.hoverZoom !== false && motion !== "minimal"
    readonly property bool ripple: a.ripple !== false
    readonly property bool shadows: a.shadows !== false
    readonly property int durShort: dur(150)
    readonly property int durMed: dur(280)
    readonly property int durLong: dur(450)
    readonly property int durXl: dur(650)

    // Bezier splines from the Material 3 expressive motion spec; the motion style
    // swaps them, exactly like the shell
    readonly property QtObject curves: QtObject {
        readonly property string m: root.motion
        readonly property list<real> standard: [0.2, 0, 0, 1, 1, 1]
        readonly property list<real> standardAccel: [0.3, 0, 1, 1, 1, 1]
        readonly property list<real> standardDecel: [0, 0, 0, 1, 1, 1]
        readonly property list<real> emphasized: m === "snappy" || m === "minimal" ? [0.2, 0, 0, 1, 1, 1] : [0.05, 0, 2 / 15, 0.06, 1 / 6, 0.4, 5 / 24, 0.82, 0.25, 1, 1, 1]
        readonly property list<real> emphasizedAccel: [0.3, 0, 0.8, 0.15, 1, 1]
        readonly property list<real> emphasizedDecel: m === "snappy" ? [0, 0, 0, 1, 1, 1] : [0.05, 0.7, 0.1, 1, 1, 1]
        readonly property list<real> spring: m === "expressive" ? [0.38, 1.21, 0.22, 1, 1, 1] : m === "snappy" ? [0.1, 0.6, 0.2, 1, 1, 1] : [0.05, 0.7, 0.1, 1, 1, 1]
        readonly property list<real> springFast: m === "expressive" ? [0.42, 1.67, 0.21, 0.9, 1, 1] : m === "snappy" ? [0.1, 0.6, 0.2, 1, 1, 1] : [0.05, 0.7, 0.1, 1, 1, 1]
    }

    // ── Files ──
    // icon and color per file kind (FolderModel's `kind`)
    readonly property var kindIcons: ({
            folder: "folder", image: "image", video: "movie", audio: "music_note", archive: "folder_zip",
            pdf: "picture_as_pdf", document: "article", spreadsheet: "table_chart", presentation: "slideshow",
            code: "code", text: "description", app: "terminal", font: "font_download", disk: "album", file: "draft"
        })
    function kindIcon(kind) {
        return kindIcons[kind] ?? "draft";
    }
    function kindColor(kind) {
        switch (kind) {
        case "folder": case "document": case "app": return accent;
        case "image": case "font": return accent3;
        case "video": case "code": return accent2;
        case "audio": case "spreadsheet": return success;
        case "archive": case "presentation": return warning;
        case "pdf": return error;
        default: return textDim;
        }
    }
}
