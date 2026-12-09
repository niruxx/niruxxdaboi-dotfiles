#!/bin/sh
set -eu

plugin_id="com.kwalls.wallpaper"
install_dir="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/wallpapers/$plugin_id"

case "${1:-}" in
    "")
        mkdir -p "$(dirname "$install_dir")"
        rm -rf "$install_dir"
        cp -R package "$install_dir"
        printf 'Installed kwalls to %s\n' "$install_dir"
        printf 'Select “kwalls” in Configure Desktop and Wallpaper.\n'
        ;;
    --uninstall)
        rm -rf "$install_dir"
        printf 'Removed kwalls from %s\n' "$install_dir"
        ;;
    -h|--help)
        printf 'Usage: %s [--uninstall]\n' "$0"
        ;;
    *)
        printf 'Unknown option: %s\nUsage: %s [--uninstall]\n' "$1" "$0" >&2
        exit 2
        ;;
esac
