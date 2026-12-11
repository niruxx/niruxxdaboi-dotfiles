#!/usr/bin/env bash
# Render the README screenshots into docs/screenshots, offscreen, from a
# throwaway config (your own settings are left alone).
#
#   tools/screenshots.sh [BUILD_DIR]      (default: build)
#
# Each shot picks a shell palette and drives the app with FLAMENCO_FILES_EVAL.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
bin="$root/${1:-build}/flamenco-files"
out="$root/docs/screenshots"
cfg="$(mktemp -d)"
trap 'rm -rf "$cfg"' EXIT
mkdir -p "$out" "$cfg/flamenco"
gh="$HOME/Documents/GitHub"
# a folder of images for the thumbnail shots: the shell's screenshots when they're around
shots_dir="${SHOTS_FOLDER:-$gh/flamenco-shell/docs/screenshots}"
[ -d "$shots_dir" ] || shots_dir="$root/docs/screenshots"

# palette, mode, roundness
theme() {
    cat > "$cfg/flamenco/settings.json" <<JSON
{"appearance": {"palette": "$1", "mode": "$2", "roundness": ${3:-1}}, "general": {"use24h": true}}
JSON
}
# view mode, grid size, window width, height
view() {
    printf '[view]\nviewMode=%s\ngridSize=%s\nwindowWidth=%s\nwindowHeight=%s\n' "$1" "${2:-72}" "${3:-1180}" "${4:-760}" > "$cfg/flamenco/files.conf"
}
# name, folder, delay, eval steps
shot() {
    echo "  $1"
    XDG_CONFIG_HOME="$cfg" XDG_CURRENT_DESKTOP=niri QT_QPA_PLATFORM=offscreen \
        FLAMENCO_FILES_SCREENSHOT="$out/$1" FLAMENCO_FILES_SCREENSHOT_DELAY="${3:-3500}" \
        FLAMENCO_FILES_EVAL="${4:-}" timeout 30 "$bin" "$2" >/dev/null 2>&1 || true
}

echo "Rendering into $out"
theme gruvbox dark;     view grid;            shot home-gruvbox.png "$HOME"
theme catppuccin dark 1.4; view grid;         shot home-catppuccin.png "$HOME" 4500 "newTab(Ops.homePath + \"/Documents\", false); newTab(Ops.homePath + \"/Downloads\", false)"
theme flamenco light;   view grid 128;        shot thumbnails-light.png "$shots_dir" 5500
theme flamenco light;   view list;            shot list-light.png "$shots_dir" 4000 "current.model.select(3, \"replace\")"
theme flamenco dark;    view grid;            shot context-menu.png "$HOME" 4500 "current.model.select(1, \"replace\"); showItemMenu(current, Qt.point(520, 150))"
theme rosepine dark;    view grid;            shot properties.png "$gh" 5500 "properties([\"$gh/flamenco-shell\"])"
theme nord dark;        view list;            shot search.png "$gh/flamenco-shell/shell" 6000 "current.openSearch(); current.model.recursive = true; current.model.filter = \"qml\""
theme dracula dark;     view grid;            shot new-folder.png "$HOME/Documents" 4000 "promptNewFolder(current)"
theme everforest light; view grid;            shot empty.png "$HOME/Templates"

# a strip of palettes, smaller windows
for p in flamenco:dark catppuccin:dark nord:light tokyonight:dark everforest:dark rosepine:light; do
    theme "${p%%:*}" "${p##*:}"; view grid 64 900 560
    shot "palette-${p%%:*}.png" "$HOME"
done
echo "done"
