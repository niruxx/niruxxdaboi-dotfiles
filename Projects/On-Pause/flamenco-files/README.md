<a id="top"></a>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/banner-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="docs/assets/banner-light.svg">
  <img alt="Flamenco Files: a Material 3 Expressive file manager for Flamenco Shell" src="docs/assets/banner-dark.svg" width="100%">
</picture>

<p align="center">
  <img src="https://img.shields.io/badge/version-0.1.0-E8466F?style=for-the-badge" alt="Version 0.1.0">
  <img src="https://img.shields.io/badge/Qt-6.7+-41CD52?style=for-the-badge&logo=qt&logoColor=white" alt="Qt 6.7+">
  <img src="https://img.shields.io/badge/Material%20Design-3%20Expressive-6750A4?style=for-the-badge&logo=materialdesign&logoColor=white" alt="Material Design 3 Expressive">
  <img src="https://img.shields.io/badge/Arch%20·%20Debian%20·%20Fedora-packages-1793D1?style=for-the-badge&logo=linux&logoColor=white" alt="Arch, Debian and Fedora packages">
  <img src="https://img.shields.io/badge/niri%20·%20Hyprland%20·%20KDE%20·%20GNOME-ready-00BCD4?style=for-the-badge" alt="niri, Hyprland, KDE and GNOME">
</p>

<p align="center">
  <a href="#gallery"><b>📸 Gallery</b></a> &nbsp;·&nbsp;
  <a href="#features"><b>✨ Features</b></a> &nbsp;·&nbsp;
  <a href="#install"><b>🚀 Install</b></a> &nbsp;·&nbsp;
  <a href="#packages"><b>📦 Packages</b></a> &nbsp;·&nbsp;
  <a href="#theming"><b>🎨 Theming</b></a> &nbsp;·&nbsp;
  <a href="#shortcuts"><b>⌨️ Shortcuts</b></a> &nbsp;·&nbsp;
  <a href="ROADMAP.md"><b>🗺️ Roadmap</b></a>
</p>

<a id="about"></a>

## 📂 About

Flamenco Files is the file manager for [Flamenco Shell](https://github.com/niruxx/flamenco-shell). It's built with Qt 6 and QML in the same Material 3 Expressive look as the shell, and it reads the shell's own settings, so it changes with them live. Pick a new palette, switch to light mode or round the corners in Flamenco Settings, and Files crossfades to match, the same way the shell does. Without the shell it still looks the part on KDE, GNOME and anywhere else.

<table>
  <tr>
    <td width="33%" valign="top">
      <h3>🎨 Made for the shell</h3>
      The shell's 13 palettes, colors from your wallpaper, the accent, roundness, fonts, icon style and motion. They're all read live from the shell's settings.
    </td>
    <td width="33%" valign="top">
      <h3>🌀 Expressive</h3>
      Spring motion, ripples, shapes that morph when pressed, a sliding view switch, illustrated empty states, and its own title bar in the Settings app's style.
    </td>
    <td width="33%" valign="top">
      <h3>🧳 Looks good anywhere</h3>
      Material Symbols and Google Sans are compiled in (352 KB), and it follows the desktop's light/dark setting. KDE and GNOME app icons are shown in "Open with".
    </td>
  </tr>
  <tr>
    <td width="33%" valign="top">
      <h3>⚡ Quick on big folders</h3>
      Folders load in the background and update in place when files change on disk. Thumbnails go to the shared freedesktop cache.
    </td>
    <td width="33%" valign="top">
      <h3>🛟 Safe</h3>
      Trash comes with an undo button. Copies and moves run in the background with progress and cancel, and a failed copy never leaves half a folder behind.
    </td>
    <td width="33%" valign="top">
      <h3>🤝 Plays well with others</h3>
      Copy and paste works with GTK and KDE file managers, bookmarks are shared with GTK apps, and drag and drop works between apps.
    </td>
  </tr>
</table>

<a id="gallery"></a>

## 📸 Gallery

<p align="center">
  <img src="docs/screenshots/home-catppuccin.png" alt="Files with the Catppuccin palette, three tabs and rounder corners" width="100%">
</p>

<table>
  <tr>
    <td width="50%" align="center"><img src="docs/screenshots/home-gruvbox.png" alt="Grid view, Gruvbox"><br><b>🗂️ Grid view</b> · Gruvbox</td>
    <td width="50%" align="center"><img src="docs/screenshots/list-light.png" alt="List view, Flamenco light"><br><b>📋 List view</b> · Flamenco light</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/thumbnails-light.png" alt="Thumbnails"><br><b>🖼️ Thumbnails</b></td>
    <td align="center"><img src="docs/screenshots/context-menu.png" alt="Context menu"><br><b>🖱️ Context menu</b> · Flamenco</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/search.png" alt="Search in subfolders"><br><b>🔍 Search in subfolders</b> · Nord</td>
    <td align="center"><img src="docs/screenshots/properties.png" alt="Properties"><br><b>ℹ️ Properties</b> · Rosé Pine</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/new-folder.png" alt="New folder dialog"><br><b>📁 Dialogs</b> · Dracula</td>
    <td align="center"><img src="docs/screenshots/empty.png" alt="Empty folder"><br><b>🌱 Empty states</b> · Everforest light</td>
  </tr>
</table>

### 🎨 Every palette the shell has

<table>
  <tr>
    <td width="33%" align="center"><img src="docs/screenshots/palette-flamenco.png" alt="Flamenco"><br><b>Flamenco</b></td>
    <td width="33%" align="center"><img src="docs/screenshots/palette-catppuccin.png" alt="Catppuccin"><br><b>Catppuccin</b></td>
    <td width="33%" align="center"><img src="docs/screenshots/palette-tokyonight.png" alt="Tokyo Night"><br><b>Tokyo Night</b></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/palette-everforest.png" alt="Everforest"><br><b>Everforest</b></td>
    <td align="center"><img src="docs/screenshots/palette-nord.png" alt="Nord light"><br><b>Nord</b> · light</td>
    <td align="center"><img src="docs/screenshots/palette-rosepine.png" alt="Rosé Pine light"><br><b>Rosé Pine</b> · light</td>
  </tr>
</table>

### 🖥️ At home on KDE Plasma

<p align="center">
  <img src="docs/screenshots/kde-plasma.png" alt="Flamenco Files on KDE Plasma, with Breeze app icons in the menu" width="85%">
</p>

On floating desktops (KDE, GNOME), Files draws a rounded window with its own title bar. On niri and Hyprland the compositor draws the corners and borders, so the window stays square.

<a id="features"></a>

## ✨ Features

### 🎨 Theme and look
- 🌈 **Follows Flamenco Shell live.** It reads the 13 palettes from the installed shell (new ones show up without a rebuild), *From wallpaper* colors through `matugen`, the accent override, light/dark, roundness, UI scale, fonts, filled or outlined icons, and the expressive, smooth, snappy or minimal motion styles.
- 🌓 **No shell? No problem.** Light/dark follows KDE's and GNOME's own setting, through the desktop portal, and switches live.
- 🔣 **Icons built in.** Material Symbols Rounded (just the 100 icons it uses, with the fill and weight axes intact) and Google Sans Flex and Code are compiled in, so there are no broken icons on any desktop.
- 🪟 **Its own title bar** in the Settings app's style, with the app badge, tabs and M3 window buttons (close turns red on hover). Drag it to move the window, double-click to maximize, or right-click for the window menu. It dims when the window loses focus, and every edge resizes the window.
- 🎛️ **Shell shortcuts in the sidebar:** a light/dark switch for the whole desktop, and a button for the shell's Appearance settings.

### 🗂️ Browsing
- 🔲 **Grid and list views.** The list has sortable columns. Both have zoom (Ctrl+wheel), rubber-band selection, type-ahead and full keyboard navigation.
- 📑 **Tabs and history.** Drop files on a tab to move them there, and middle-click to close one.
- 🧭 **Breadcrumb path bar.** Click the empty end or press Ctrl+L to type a path, and press Tab to complete it.
- 🔍 **Search.** Filter the current folder, or search every subfolder.
- 🖼️ **Thumbnails** for images, plus videos (`ffmpegthumbnailer`) and PDFs (`pdftoppm`), shared with other file managers through `~/.cache/thumbnails`.

### 📦 Files
- 🚚 **Copy and move in the background**, with progress and cancel.
- 🗑️ **Trash with undo**, plus restore and empty, and delete permanently.
- ✏️ **The basics:** rename, new file or folder, links, and extract or compress archives (`bsdtar`).
- 📋 **Clipboard** that works both ways with GTK and KDE file managers.
- 🫳 **Drag and drop** between folders, tabs, the sidebar and other apps. Hold a drag over a folder to open it.
- 🧩 **"Open with"** shows the apps for a file type with their real icons, lets you pick any other app, and can change the default app.
- ℹ️ **Properties:** folder sizes, dates, permissions, an executable switch, and drive usage.

### 📍 Places
- 🏠 **XDG folders, with their own folder icons.**
- 🔖 **Bookmarks**, shared with GTK apps and file choosers.
- 💾 **Drives** with usage meters, and mount, unmount and eject (`udisksctl`).
- 💻 **Terminal here** opens the terminal set in the shell's settings.

<a id="install"></a>

## 🚀 Install

Ready-made packages are built into `dist/`. [Build them yourself](#packages) for your release.

| | Distro | Install with |
| :---: | --- | --- |
| <img src="https://img.shields.io/badge/-Arch-1793D1?style=flat-square&logo=archlinux&logoColor=white" alt="Arch"> | Arch Linux | `sudo pacman -U dist/flamenco-files-*-x86_64.pkg.tar.zst` |
| <img src="https://img.shields.io/badge/-Debian-A81D33?style=flat-square&logo=debian&logoColor=white" alt="Debian"> | Debian 13+ | `sudo apt install ./dist/flamenco-files_*_amd64.deb` |
| <img src="https://img.shields.io/badge/-Fedora-51A2DA?style=flat-square&logo=fedora&logoColor=white" alt="Fedora"> | Fedora 41+ | `sudo dnf install ./dist/flamenco-files-*.x86_64.rpm` |

> [!NOTE]
> Files needs **Qt 6.7 or newer**. Debian 13 (Qt 6.8), current Fedora and Arch have that, but Ubuntu 24.04 (Qt 6.4) doesn't. A package built for one release of a distro is meant for that release.

**🧷 Make it the default file manager.** Pick **Files** under Settings → Default apps in the shell, or run:

```sh
flamenco defaults set files flamenco-files.desktop          # with Flamenco Shell
xdg-mime default flamenco-files.desktop inode/directory     # anywhere else
```

**🧰 Optional extras.** `matugen` (colors from the wallpaper), `udisks2` (mounting drives), `ffmpegthumbnailer` (video thumbnails) and `poppler` (PDF thumbnails).

<a id="packages"></a>

## 📦 Building the packages yourself

One script builds any of the packages into `dist/`:

```sh
packaging/build-packages.sh            # all three
packaging/build-packages.sh arch       # or just one: arch | debian | fedora
```

| Package | What you need |
| --- | --- |
| 🏔️ **Arch** | `makepkg` (`base-devel`) on Arch, otherwise podman or docker |
| 🌀 **Debian** | podman or docker (it builds inside a `debian:stable` container) |
| 🎩 **Fedora** | podman or docker (it builds inside a `fedora:latest` container) |

The containers mean each package links against that distro's own Qt, whatever system you build on. To target another release, choose the image:

```sh
DEBIAN_IMAGE=docker.io/library/debian:testing packaging/build-packages.sh debian
FEDORA_IMAGE=registry.fedoraproject.org/fedora:42 packaging/build-packages.sh fedora
```

Each package also comes with a debug-symbols package (`-debug`, `-dbgsym`, `-debuginfo`), which you don't need to install.

<details>
<summary><b>🔧 Building by hand, without the script</b></summary>

| Distro | Files | Commands |
| --- | --- | --- |
| Arch | `packaging/arch/PKGBUILD` | `cd packaging/arch && makepkg -si` |
| Debian | `packaging/debian/` (debhelper) | `cp -r packaging/debian debian && dpkg-buildpackage -us -uc -b` (the `.deb` lands in the parent folder) |
| Fedora | `packaging/fedora/flamenco-files.spec` | put `flamenco-files-0.1.0.tar.gz` of the source in `~/rpmbuild/SOURCES`, then `rpmbuild -bb packaging/fedora/flamenco-files.spec` |

Build dependencies:

- **Arch:** `cmake qt6-base qt6-declarative`
- **Debian:** `build-essential debhelper cmake qt6-base-dev qt6-declarative-dev qt6-declarative-dev-tools`
- **Fedora:** `rpm-build cmake gcc-c++ qt6-qtbase-devel qt6-qtdeclarative-devel desktop-file-utils`

To release a new version, bump `project(... VERSION …)` in `CMakeLists.txt`, `pkgver` in the PKGBUILD, `Version:` and `%changelog` in the spec, and add an entry to `packaging/debian/changelog`.

</details>

## 🛠️ Build from source

```sh
cmake -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
cmake --build build
./build/flamenco-files            # try it from the build folder
sudo cmake --install build        # or install it
```

<a id="theming"></a>

## 🎨 How the theming works

| From the shell | Where Files reads it |
| --- | --- |
| 🎨 Palette, mode, accent, roundness, scale, fonts, icon style, motion | `~/.config/flamenco/settings.json` (`appearance`), watched live |
| 🌈 Palette colors | the installed shell's `Commons/Palettes.qml`, with a bundled copy as a fallback (`tools/sync-palettes.py` regenerates it) |
| 🖼️ Colors from the wallpaper | `matugen`, run on `wallpaper.current`, as the shell does |
| 💻 Terminal, 24-hour clock | `general.terminal`, `general.use24h` |
| 🧩 App icons ("Open with") | the shell's App Theming icon theme, then KDE's, GNOME's or GTK's icon theme |

The shell is found at `$FLAMENCO_SHELL_DIR`, then `~/.local/share/flamenco-shell/shell`, then `/usr/share/flamenco-shell/shell`. Without it, Files uses the Flamenco palette, in light or dark to match the desktop.

Files keeps its own view preferences in `~/.config/flamenco/files.conf`.

<a id="shortcuts"></a>

## ⌨️ Shortcuts

| Keys | Action | Keys | Action |
| --- | --- | --- | --- |
| <kbd>Ctrl</kbd>+<kbd>L</kbd> | Type a path (<kbd>Tab</kbd> completes) | <kbd>Ctrl</kbd>+<kbd>F</kbd> | Search |
| <kbd>Ctrl</kbd>+<kbd>T</kbd> / <kbd>W</kbd> | New / close tab | <kbd>Ctrl</kbd>+<kbd>Tab</kbd>, <kbd>Alt</kbd>+<kbd>1…9</kbd> | Switch tabs |
| <kbd>Alt</kbd>+<kbd>←</kbd> / <kbd>→</kbd> / <kbd>↑</kbd> | Back / forward / up | <kbd>Backspace</kbd> | Back |
| <kbd>Ctrl</kbd>+<kbd>C</kbd> / <kbd>X</kbd> / <kbd>V</kbd> | Copy / cut / paste | <kbd>Ctrl</kbd>+<kbd>Z</kbd> | Undo |
| <kbd>F2</kbd> | Rename | <kbd>Del</kbd> / <kbd>Shift</kbd>+<kbd>Del</kbd> | Trash / delete |
| <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>N</kbd> | New folder | <kbd>Ctrl</kbd>+<kbd>H</kbd> | Hidden files |
| <kbd>Ctrl</kbd>+<kbd>1</kbd> / <kbd>2</kbd> | Grid / list | <kbd>Ctrl</kbd>+<kbd>+</kbd> / <kbd>−</kbd> / <kbd>0</kbd> | Zoom |
| <kbd>Alt</kbd>+<kbd>Enter</kbd> | Properties | <kbd>F4</kbd> | Terminal here |
| <kbd>Ctrl</kbd>+<kbd>D</kbd> | Bookmark | <kbd>F9</kbd> | Sidebar |
| <kbd>F11</kbd> | Full screen | <kbd>Ctrl</kbd>+<kbd>N</kbd> | New window |

<kbd>F1</kbd> shows them all in the app.

## 🧰 Development

```
src/        🧠 C++ backend: shell theme bridge, folder model, file operations, places, thumbnails, apps
qml/        🎨 the UI. Theme.qml is a port of the shell's Theme; Widgets/ mirrors the shell's widgets
data/       🔣 compiled-in fonts and icon map, palettes fallback, .desktop file, app icon
packaging/  📦 build-packages.sh, Arch PKGBUILD, Debian debian/, Fedora spec
tools/      🛠️ subset-fonts.py, sync-palettes.py, screenshots.sh, readme-banner.py
```

| Tool | What it does |
| --- | --- |
| `tools/subset-fonts.py` | Rebuilds the compiled-in fonts and `data/icons.json`. **Run it after using a new Material Symbol**; until then the app logs `icon not in the bundled font: …`. Needs `fonttools`. |
| `tools/screenshots.sh` | Renders every screenshot in this README, offscreen, without touching your settings |
| `tools/readme-banner.py` | Draws the banners in `docs/assets/` |
| `tools/sync-palettes.py` | Refreshes the bundled copy of the shell's palettes |

Development switches:

- `FLAMENCO_FILES_SCREENSHOT=out.png` saves the window after it loads and then quits. `FLAMENCO_FILES_SCREENSHOT_DELAY` sets the wait in ms. It works with `QT_QPA_PLATFORM=offscreen`.
- `FLAMENCO_FILES_EVAL="js; js; …"` runs each step against the window, one every 700 ms, and prints the result. For example, `FLAMENCO_FILES_EVAL='prefs.viewMode = "list"; current.navigate("/usr")'`.
- `QT_FORCE_STDERR_LOGGING=1` shows QML warnings in the terminal. Otherwise Qt may send them to the systemd journal.

## 🗺️ Roadmap

What's next, one feature at a time, is in **[ROADMAP.md](ROADMAP.md)**. It starts with a conflict dialog, inline rename, undo/redo history, and *Show in folder* from other apps.

<p align="right"><a href="#top">⬆️ Back to top</a></p>
