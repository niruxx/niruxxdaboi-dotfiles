use tauri::{AppHandle, Manager, WebviewUrl, WebviewWindowBuilder};

/// Injected into the mini search-browser window on every page load. Draws a
/// small floating back/reload/forward pill in the top-right corner — the
/// window itself has no browser chrome (WebView2 gives us a bare content
/// surface, no back/forward/address bar), so this is the only navigation UI
/// the user gets. Plain DOM APIs + inline styles only: the page's own CSS
/// can't be relied on (arbitrary third-party sites), and script-src CSPs on
/// the page don't apply to scripts the host injects before document scripts
/// run.
const TOOLBAR_SCRIPT: &str = r#"
(function () {
  function inject() {
    if (document.getElementById('__ntorrent_toolbar__')) return;
    var bar = document.createElement('div');
    bar.id = '__ntorrent_toolbar__';
    bar.style.cssText = 'position:fixed;top:10px;right:10px;z-index:2147483647;display:flex;gap:2px;padding:4px;border-radius:999px;background:rgba(20,20,20,0.72);backdrop-filter:blur(6px);box-shadow:0 2px 8px rgba(0,0,0,0.35);font-family:system-ui,sans-serif;';
    function button(label, title, action) {
      var b = document.createElement('button');
      b.textContent = label;
      b.title = title;
      b.style.cssText = 'all:unset;cursor:pointer;width:26px;height:26px;display:flex;align-items:center;justify-content:center;border-radius:999px;color:#fff;font-size:14px;line-height:1;box-sizing:border-box;';
      b.onmouseenter = function () { b.style.background = 'rgba(255,255,255,0.2)'; };
      b.onmouseleave = function () { b.style.background = 'transparent'; };
      b.onclick = action;
      return b;
    }
    bar.appendChild(button('←', 'Back', function () { history.back(); }));
    bar.appendChild(button('↻', 'Reload', function () { location.reload(); }));
    bar.appendChild(button('→', 'Forward', function () { history.forward(); }));
    (document.body || document.documentElement).appendChild(bar);
  }
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', inject);
  } else {
    inject();
  }
  window.addEventListener('pageshow', inject);
})();
"#;

const WINDOW_LABEL: &str = "search-browser";

/// Opens (or reuses) a small in-app browser window pointed at a torrent
/// search provider's results page, so the user isn't kicked out to their
/// system browser just to search. Only http(s) URLs are allowed — this is
/// meant for search-provider result pages, not arbitrary local/file/custom
/// scheme navigation.
#[tauri::command]
pub async fn open_search_browser(app: AppHandle, url: String, title: String) -> Result<(), String> {
    let parsed = url::Url::parse(&url).map_err(|e| e.to_string())?;
    if parsed.scheme() != "http" && parsed.scheme() != "https" {
        return Err("only http(s) URLs can be opened here".to_string());
    }

    if let Some(win) = app.get_webview_window(WINDOW_LABEL) {
        win.navigate(parsed).map_err(|e| e.to_string())?;
        let _ = win.set_title(&title);
        let _ = win.unminimize();
        let _ = win.set_focus();
        return Ok(());
    }

    WebviewWindowBuilder::new(&app, WINDOW_LABEL, WebviewUrl::External(parsed))
        .title(title)
        .inner_size(1180.0, 820.0)
        .min_inner_size(600.0, 400.0)
        .initialization_script(TOOLBAR_SCRIPT)
        .build()
        .map_err(|e| e.to_string())?;

    Ok(())
}
