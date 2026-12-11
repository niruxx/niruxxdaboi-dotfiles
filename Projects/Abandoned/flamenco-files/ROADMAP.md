# 🗺️ Roadmap

These are the features Flamenco Files still lacks compared with GNOME Files (Nautilus) and other mainstream file managers. They're ordered roughly by how often people will miss them, and each item is sized to be worked on and shipped on its own. Tick an item off when it lands, and add a line to the README's feature list.

## 1. Everyday essentials

- [ ] **Conflict dialog for copy and move.** Ask what to do when a file already exists: *Replace*, *Skip* or *Keep both*, with an *Apply to all* option, and *Merge* for folders. Show both files' size, date and thumbnail. Today, conflicting files are silently renamed to "name (2)".
  - Where: `FileOps::transfer` (pause the worker and ask through a queued signal), a new `ConflictDialog.qml`.
- [ ] **Inline rename.** Press F2 or slow-click a selected name to edit it in place in the grid and the list, instead of opening a dialog. The text before the extension is selected, Enter commits and Esc cancels.
- [ ] **Undo and redo history.** A stack of operations (trash, move, rename, copy, new folder), with Ctrl+Z and Ctrl+Shift+Z. Today only the last action can be undone, and there is no redo.
- [ ] **Show in folder from other apps (`org.freedesktop.FileManager1`).** Provide the D-Bus interface browsers and other apps call for "Show in folder" (`ShowItems`, `ShowFolders`, `ShowItemProperties`). This needs the single-instance work below.
- [ ] **Single instance.** A second launch opens a new tab or window in the running app rather than starting another process (D-Bus `org.flamenco.Files`).
- [ ] **Restore tabs.** Reopen the last session's tabs and folders when started without arguments.

## 2. Finding things

- [ ] **Recent files.** A *Recent* place in the sidebar, read from `~/.local/share/recently-used.xbel` (the same list GTK apps write to), with *Remove from recent*.
- [ ] **Starred files.** Star files and folders, and list them in a *Starred* place. Store the stars in Files' own file. GNOME uses Tracker; that can come later.
- [ ] **Better search.** Filter chips for *when* (today, this week, a date range) and *what* (documents, images, folders…). Search file contents through `localsearch` (Tracker) or `ripgrep` when available. Matches should be highlighted in names.
- [ ] **Search from type-ahead.** As an option, typing in a folder starts a search, as in Nautilus.

## 3. Viewing

- [ ] **Quick preview (Space).** Preview the selected file without opening an app: images, text and code, PDFs (first pages), audio and video (Qt Multimedia), and folder contents. Arrow keys move through the folder. Nautilus does this with Sushi.
- [ ] **System thumbnailers.** Use the `.thumbnailer` entries in `/usr/share/thumbnailers` so any installed thumbnailer works (fonts, ebooks, office files, 3D models…), rather than only images, ffmpegthumbnailer and pdftoppm.
- [ ] **Per-folder view settings.** Remember grid/list, zoom and sort order per folder, for example list view for Downloads sorted by date.
- [ ] **List view columns.** Choose which columns show (permissions, owner, created, accessed…), resize them, and expand folders as a tree.
- [ ] **Translations.** Load `.qm` files through `qsTr` and ship a template (`lupdate`) for translators.
- [ ] **Accessibility.** Screen reader names and roles for views, items and buttons (`Accessible.*`), plus a check of keyboard focus order and contrast.

## 4. Files and folders

- [ ] **Batch rename.** Rename many files at once with find and replace or a pattern such as `Photo [n]` or `[original] [date]`, with a live preview.
- [ ] **New document from templates.** List the files in `~/Templates` under *New* (as Nautilus does) next to *Empty file*.
- [ ] **Compress options.** Pick the format (`.zip`, `.tar.xz`, `.7z`) and an optional password, and show progress.
- [ ] **Permissions and ownership in Properties.** Edit read/write/execute for owner, group and others, and change the group. Apply changes to a folder's contents recursively.
- [ ] **Open as administrator.** Browse root-owned folders and edit files through `pkexec` or `admin://` (GVFS).
- [ ] **Scripts and custom actions.** Run user scripts from `~/.local/share/flamenco-files/scripts` on the selection, like Nautilus scripts or Dolphin service menus.
- [ ] **Trash on other drives.** Show `.Trash-$UID` folders on removable and secondary drives in the Trash view, and empty them too.

## 5. Places and devices

- [ ] **Network locations.** Browse SMB, SFTP, FTP and WebDAV shares and connect to a server. Probably done through GVFS (`gio mount`, then browse the FUSE path in `/run/user/$UID/gvfs`). Also show phones over MTP and cameras.
- [ ] **Cloud accounts.** Google Drive and OneDrive, through GNOME Online Accounts and GVFS, or through rclone mounts.
- [ ] **Encrypted drives.** Unlock LUKS volumes with a password dialog (`udisksctl unlock`), then mount them.
- [ ] **Sidebar editing.** Drag folders into the sidebar to bookmark them, drag to reorder bookmarks, and rename them (the GTK bookmarks file supports labels).
- [ ] **Other Locations page.** One page for every drive, partition and network share, with usage, as in Nautilus.

## 6. Desktop integration

- [ ] **File chooser portal.** An `xdg-desktop-portal` FileChooser backend, so open and save dialogs in every app use Flamenco Files' look. This is ambitious and probably a separate small process.
- [ ] **Desktop notifications.** Notify through the shell when a long copy, move or extraction finishes while the window isn't focused.
- [ ] **Shell plugin.** A Flamenco Shell launcher extension that searches files and opens results in Files.
