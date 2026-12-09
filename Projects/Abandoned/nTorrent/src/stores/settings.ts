import { create } from "zustand";
import { DEFAULT_SEARCH_PROVIDERS } from "../lib/searchProviders";
import { getSettings, setSettings } from "../lib/tauri-bridge";
import type { Settings, ThemeMode, UiStyle } from "../lib/types";

const DEFAULT_SETTINGS: Settings = {
  onboarding_completed: false,
  file_associations_enabled: false,
  theme: "system",
  background_animation: "none",
  ui_style: "material",
  immersive_background: false,
  reduce_motion: false,
  language: "en",
  hide_zero_values: false,
  torrent_order: [],
  alltime_downloaded_bytes: 0,
  alltime_uploaded_bytes: 0,
  download_dir: null,
  incomplete_download_dir: null,
  bind_interface: null,
  listen_port: null,
  download_limit_kbps: null,
  upload_limit_kbps: null,
  schedule_enabled: false,
  schedule: [],
  portmap_provider: "auto",
  pia_gateway: null,
  pia_token: null,
  max_active_downloads: null,
  global_max_connections: null,
  content_layout: "original",
  torrent_stop_condition: "none",
  delete_torrent_file_after_add: false,
  copy_torrent_files_to: null,
  append_incomplete_extension: false,
  keep_unselected_in_unwanted_folder: false,
  recursive_download_dialog_enabled: false,
  watched_folder: null,
  show_free_space_in_status_bar: false,
  show_external_ip_in_status_bar: false,
  start_with_windows: false,
  start_minimized: false,
  close_to_tray: true,

  dht_enabled: true,
  dht_bootstrap_nodes: [
    "dht.libtorrent.org:25401",
    "dht.transmissionbt.com:6881",
    "router.bittorrent.com:6881",
  ],
  pex_enabled: true,
  local_peer_discovery_enabled: true,
  proxy_enabled: false,
  proxy_host: null,
  proxy_port: null,
  proxy_username: null,
  proxy_password: null,
  ip_filter_enabled: false,
  ip_filter_blocklist_url: null,
  ip_filter_allowlist_url: null,
  ip_filter_apply_to_trackers: false,
  rate_limit_exempt_lan_peers: false,
  rate_limit_account_protocol_overhead: false,

  torrent_verification_enabled: true,
  process_memory_priority: "normal",
  torrent_filesize_limit_mb: null,
  recheck_on_completion: false,
  refresh_interval_ms: 1500,
  resolve_peer_hostnames: true,
  resolve_peer_countries: true,
  confirm_removal_of_all_tags: true,
  confirm_removal_of_tracker_from_all_torrents: true,
  reannounce_on_ip_port_change: false,
  download_tracker_favicon: false,
  enable_speed_graphs: true,
  enable_embedded_tracker: false,
  embedded_tracker_port: 9000,
  embedded_tracker_port_forwarding: false,
  enable_mark_of_the_web: true,
  ignore_ssl_errors: false,

  web_ui_enabled: false,
  web_ui_port: 3030,
  web_ui_bind_all: false,
  web_ui_token: null,
  rss_feeds: [],
  rss_rules: [],
  rss_poll_minutes: 15,
  rss_seen: [],
  search_providers: DEFAULT_SEARCH_PROVIDERS,
  torrent_labels: {},
};

function resolveIsDark(theme: ThemeMode): boolean {
  if (theme === "system") return window.matchMedia("(prefers-color-scheme: dark)").matches;
  return theme === "dark";
}

function applyTheme(theme: ThemeMode) {
  document.documentElement.classList.toggle("dark", resolveIsDark(theme));
}

function applyReduceMotion(reduceMotion: boolean) {
  document.documentElement.classList.toggle("reduce-motion", reduceMotion);
}

function applyUiStyle(uiStyle: UiStyle) {
  document.documentElement.setAttribute("data-ui-style", uiStyle);
}

/** Only meaningful while a background animation is actually running — with
 * "none" selected there'd be nothing to show through the translucent UI. */
function applyImmersiveBackground(immersive: boolean, backgroundAnimation: Settings["background_animation"]) {
  document.documentElement.classList.toggle(
    "immersive-bg",
    immersive && backgroundAnimation !== "none",
  );
}

interface SettingsState {
  settings: Settings;
  loaded: boolean;
  saving: boolean;
  init: () => Promise<void>;
  update: (patch: Partial<Settings>) => Promise<void>;
  setTheme: (theme: ThemeMode) => void;
}

let initPromise: Promise<void> | null = null;

export const useSettingsStore = create<SettingsState>((set, get) => ({
  settings: DEFAULT_SETTINGS,
  loaded: false,
  saving: false,

  init: () => {
    if (initPromise) return initPromise;
    initPromise = (async () => {
      try {
        const settings = await getSettings();
        applyTheme(settings.theme);
        applyReduceMotion(settings.reduce_motion);
        applyUiStyle(settings.ui_style);
        applyImmersiveBackground(settings.immersive_background, settings.background_animation);
        set({ settings, loaded: true });
      } catch {
        applyTheme("system");
        set({ loaded: true });
      }
    })();
    return initPromise;
  },

  update: async (patch) => {
    const next = { ...get().settings, ...patch };
    set({ settings: next, saving: true });
    if (patch.theme) applyTheme(patch.theme);
    if (patch.reduce_motion !== undefined) applyReduceMotion(patch.reduce_motion);
    if (patch.ui_style) applyUiStyle(patch.ui_style);
    if (patch.immersive_background !== undefined || patch.background_animation !== undefined) {
      applyImmersiveBackground(next.immersive_background, next.background_animation);
    }
    try {
      await setSettings(next);
    } finally {
      set({ saving: false });
    }
  },

  // Instant local theme toggle (used by the top-bar quick toggle), persisted
  // through the same backend-backed `update` path.
  setTheme: (theme) => {
    void get().update({ theme });
  },
}));

applyTheme("system");

window.matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => {
  if (useSettingsStore.getState().settings.theme === "system") {
    applyTheme("system");
  }
});
