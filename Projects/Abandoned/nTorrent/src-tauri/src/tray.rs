use tauri::menu::{Menu, MenuItem, PredefinedMenuItem};
use tauri::tray::{MouseButton, MouseButtonState, TrayIconBuilder, TrayIconEvent};
use tauri::{AppHandle, Emitter, Manager};

use crate::state::AppState;

/// Emitted to the frontend when a tray menu item wants to jump to a specific
/// section of the app — payload is one of the `Section` union's string
/// values (see `src/stores/ui.ts`).
pub const NAVIGATE_EVENT: &str = "tray://navigate";

fn show_main_window(app: &AppHandle) {
    if let Some(window) = app.get_webview_window("main") {
        let _ = window.unminimize();
        let _ = window.show();
        let _ = window.set_focus();
    }
}

/// Builds the tray icon and its menu (Open, Pause/Resume All, quick
/// navigation, Quit). Runs once at startup from `setup()`.
pub fn setup(app: &AppHandle) -> tauri::Result<()> {
    let open_item = MenuItem::with_id(app, "open", "Open nTorrent", true, None::<&str>)?;
    let pause_all = MenuItem::with_id(app, "pause_all", "Pause All", true, None::<&str>)?;
    let resume_all = MenuItem::with_id(app, "resume_all", "Resume All", true, None::<&str>)?;
    let nav_downloading =
        MenuItem::with_id(app, "nav_downloading", "Downloading", true, None::<&str>)?;
    let nav_seeding = MenuItem::with_id(app, "nav_seeding", "Seeding", true, None::<&str>)?;
    let nav_settings = MenuItem::with_id(app, "nav_settings", "Settings", true, None::<&str>)?;
    let quit = MenuItem::with_id(app, "quit", "Quit nTorrent", true, None::<&str>)?;

    let menu = Menu::with_items(
        app,
        &[
            &open_item,
            &PredefinedMenuItem::separator(app)?,
            &pause_all,
            &resume_all,
            &PredefinedMenuItem::separator(app)?,
            &nav_downloading,
            &nav_seeding,
            &nav_settings,
            &PredefinedMenuItem::separator(app)?,
            &quit,
        ],
    )?;

    TrayIconBuilder::with_id("main-tray")
        .icon(app.default_window_icon().cloned().expect("app icon is configured in tauri.conf.json"))
        .tooltip("nTorrent")
        .menu(&menu)
        .show_menu_on_left_click(false)
        .on_menu_event(|app, event| match event.id().as_ref() {
            "open" => show_main_window(app),
            "quit" => app.exit(0),
            "pause_all" => {
                let api = app.state::<AppState>().api.clone();
                tauri::async_runtime::spawn(async move {
                    crate::commands::torrents::pause_all_impl(&api).await;
                });
            }
            "resume_all" => {
                let api = app.state::<AppState>().api.clone();
                tauri::async_runtime::spawn(async move {
                    crate::commands::torrents::resume_all_impl(&api).await;
                });
            }
            "nav_downloading" => {
                show_main_window(app);
                let _ = app.emit(NAVIGATE_EVENT, "downloading");
            }
            "nav_seeding" => {
                show_main_window(app);
                let _ = app.emit(NAVIGATE_EVENT, "seeding");
            }
            "nav_settings" => {
                show_main_window(app);
                let _ = app.emit(NAVIGATE_EVENT, "settings");
            }
            _ => {}
        })
        .on_tray_icon_event(|tray, event| {
            if let TrayIconEvent::Click { button: MouseButton::Left, button_state: MouseButtonState::Up, .. } =
                event
            {
                show_main_window(tray.app_handle());
            }
        })
        .build(app)?;

    Ok(())
}
