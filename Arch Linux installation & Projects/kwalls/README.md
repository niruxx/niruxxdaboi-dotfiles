<div align="center">

# 🎞️ kwalls

### Bring your desktop to life.

**A lightweight KDE Plasma 6 wallpaper plugin for videos and animated GIFs.**

[Features](#-features) · [Install](#-installation) · [Usage](#-usage) · [Supported media](#-supported-media) · [License](#-license)

</div>

---

## ✨ Features

- 🎬 Use local videos such as MP4, MOV, WebM, and more
- 🌈 Set animated GIFs as your wallpaper
- 🔎 Browse square media cards, with a small live preview for the selected file
- 🔇 Keep playback muted, with automatic looping
- 🖼️ Choose **Fill and crop**, **Fit**, **Stretch**, or **Center at source size**
- 👤 Install for your user without changing system files

> Video playback depends on the codecs available to Qt Multimedia on your system. GIF playback uses Qt Quick's `AnimatedImage` support.
> Visible video cards play muted looping previews while the wallpaper settings window is open. The grid is virtualized, so only cards in or near the visible area create players; those preview players close with the settings window.

## 📋 Requirements

- KDE Plasma 6
- Qt 6 QML modules `QtMultimedia` and `QtQuick.Dialogs`
- Qt 6 FolderListModel QML module (`Qt.labs.folderlistmodel`)

On Debian or Ubuntu, install the QML modules with:

```sh
sudo apt install qml6-module-qtmultimedia qml6-module-qtquick-dialogs qml6-module-qt-labs-folderlistmodel
```

## 📦 Installation

### Install with the script

From the repository root, run:

```sh
./install.sh
```

The script copies `package/` to your user wallpaper directory:

```text
${XDG_DATA_HOME:-$HOME/.local/share}/plasma/wallpapers/com.kwalls.wallpaper
```

It installs only for the current user. It does not install system packages or require `sudo`. To remove kwalls with the script:

```sh
./install.sh --uninstall
```

### Install manually

Copy the package directory to the same location yourself:

```sh
mkdir -p "${XDG_DATA_HOME:-$HOME/.local/share}/plasma/wallpapers"
cp -R package "${XDG_DATA_HOME:-$HOME/.local/share}/plasma/wallpapers/com.kwalls.wallpaper"
```

To uninstall, remove the installed directory:

```sh
rm -r "${XDG_DATA_HOME:-$HOME/.local/share}/plasma/wallpapers/com.kwalls.wallpaper"
```

Alternatively, install with KDE's package tool if `kpackagetool6` is available:

```sh
kpackagetool6 --type Plasma/Wallpaper --install ./package
```

## 🖥️ Usage

1. Right-click the desktop and open **Configure Desktop and Wallpaper**.
2. Select **kwalls** as the wallpaper type.
3. Choose a folder to browse square media cards. Selecting a card previews and applies it immediately, or browse directly to a file.
4. Choose a display mode and apply the settings.

If kwalls does not appear after installation, restart Plasma Shell:

```sh
systemctl --user restart plasma-plasmashell.service
```

## 🎥 Supported media

The file and folder browsers include common video extensions: `mp4`, `m4v`, `mov`, `webm`, `mkv`, `avi`, `ogv`, `ogg`, `mpg`, `mpeg`, `mpe`, `mpv`, `m2v`, `ts`, `mts`, `m2ts`, `3gp`, `3g2`, `flv`, `wmv`, `asf`, `vob`, and `f4v`, along with `gif`. This list covers common containers; actual playback still depends on Qt Multimedia and available system codecs. Some files may not play even when their extension appears in the browser.

## 📄 License

MIT
