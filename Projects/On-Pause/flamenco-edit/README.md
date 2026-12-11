# ✏️ Flamenco Edit

A Qt 6 text and code editor in the Material 3 Expressive style of [Flamenco Shell](https://github.com/niruxx/flamenco-shell). It is built from the same parts as [Flamenco Files](https://github.com/niruxx/flamenco-files), so the two look and move alike. It reads the shell's settings and follows them live: change the palette, light/dark mode, accent, roundness, fonts, icon style or motion in Flamenco Settings and Edit cross-fades along with the shell.

<p align="center">
  <img src="docs/screenshots/dark-gruvbox.png" alt="Edit with the Gruvbox palette and the folder sidebar" width="49%">
  <img src="docs/screenshots/light-catppuccin.png" alt="Edit with the Catppuccin light palette, rounder corners and find and replace" width="49%">
</p>

## ✨ Features

- **Follows the shell's theme.** Edit reads `~/.config/flamenco/settings.json` and the installed shell's palettes, so new palettes show up without a rebuild. It follows *From wallpaper* colors (through `matugen`), the accent override, dark/light mode, roundness, UI scale, the shell's sans and mono fonts, filled or outlined icons, and the expressive, smooth, snappy or minimal motion styles.
- **Syntax colors from your palette.** Highlighting uses KSyntaxHighlighting (the engine Kate uses, with 300+ languages). The colors aren't a KDE theme: they come from the shell's palette, the same way `flamenco` themes kitty, foot and VS Code. Keywords use the accent, strings the green, numbers the yellow, and so on, so code in Edit matches code in your terminal.
- **Expressive UI.** It has the Settings/Files layout, pill tabs with an unsaved dot, spring animations, ripples, shapes that morph when pressed, a floating find-and-replace card, and status-bar chips that open their pickers.
- **Its own title bar**, like Files. Drag it to move the window, double-click it to maximize, or right-click it for the window menu. Every edge resizes the window.
- **Editing.** Auto-indent, auto-closing brackets and quotes, smart Home, Tab/Shift+Tab on selections, toggle comment (`Ctrl+/`), duplicate, delete and move lines, case changes, sort lines, trim trailing spaces, bracket matching, and go to line (`Ctrl+L`).
- **Find and replace** with case, whole-word and regex modes (`\1` groups) and a live match count.
- **Files done carefully.** Saves are atomic and write through symlinks, so dotfiles stay links. Edit keeps the encoding (UTF-8, UTF-16 or Latin-1, with or without a BOM) and the line endings (LF or CRLF) each file came with. If another program changes a file, Edit reloads it, or shows a banner when you have unsaved edits.
- **Folder sidebar** (`F9`): a tree of the current file's folder, or of a folder you open. You can create files and folders, show them in Files, or open a terminal there (the terminal from the shell's settings).
- **One window.** Opening files from Files, the launcher or a terminal adds tabs to the running window; `flamenco-edit --new-window` starts a separate one. Your open files come back next time.

## 🚀 Install

On Arch:

```sh
cd packaging/arch && makepkg -si
```

To build by hand you need Qt 6.7 or newer and KSyntaxHighlighting (KF6):

| Distro | Build dependencies |
| --- | --- |
| Arch | `cmake qt6-base qt6-declarative syntax-highlighting` |
| Debian 13+ | `cmake qt6-base-dev qt6-declarative-dev libkf6syntaxhighlighting-dev` |
| Fedora | `cmake qt6-qtbase-devel qt6-qtdeclarative-devel kf6-syntax-highlighting-devel` |

```sh
cmake -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
cmake --build build
sudo cmake --install build
```

Flamenco Shell is optional. Material Symbols, Google Sans Flex and Google Sans Code are compiled in. Without the shell, Edit uses the Flamenco palette and follows the desktop's light or dark mode.

To make it the default text editor, pick **Edit** under Settings → Default apps in the shell, or run `flamenco defaults set text flamenco-edit.desktop`.

## ⌨️ Shortcuts

| Keys | Action | Keys | Action |
| --- | --- | --- | --- |
| `Ctrl+N` / `Ctrl+O` | New / open | `Ctrl+S` / `Ctrl+Shift+S` | Save / save as |
| `Ctrl+F` / `Ctrl+H` | Find / replace | `F3` / `Shift+F3` | Next / previous match |
| `Ctrl+L` | Go to line | `Ctrl+/` | Toggle comment |
| `Ctrl+D` | Duplicate line | `Ctrl+Shift+K` | Delete line |
| `Alt+↑` / `Alt+↓` | Move line | `Ctrl+U` / `Ctrl+Shift+U` | Upper / lower case |
| `Ctrl+` `+` / `−` / `0` | Zoom | `Alt+Z` | Wrap lines |
| `Ctrl+W` / `Ctrl+Tab` | Close / next tab | `F9` | Sidebar |
| `Ctrl+,` | Preferences | `F1` | All shortcuts |

## 🛠️ Development

- `src/shelltheme.*` and `qml/Theme.qml` / `qml/Widgets/` are shared with Flamenco Files. The syntax palette (`ShellTheme::syntax`) is a port of `ansi_palette()` in the shell's `bin/flamenco`.
- After using a new Material Symbol, run `tools/subset-fonts.py` (needs `fonttools`) to add it to the embedded font.
- `tools/sync-palettes.py` refreshes the bundled fallback palettes from the shell.
- `FLAMENCO_EDIT_SCREENSHOT=out.png` saves the window and quits (works with `QT_QPA_PLATFORM=offscreen`). `FLAMENCO_EDIT_EVAL="js; js"` runs steps against the window.
