import type { SearchProvider } from "./types";

/**
 * Mirrors `default_search_providers()` in src-tauri/src/settings.rs — keep
 * both in sync. Deliberately legal-content sources only, not general
 * torrent-indexer sites (see the doc comment on the Rust side for why).
 */
export const DEFAULT_SEARCH_PROVIDERS: SearchProvider[] = [
  {
    id: "internet-archive",
    name: "Internet Archive",
    url_template: "https://archive.org/search?query={query}",
  },
  {
    id: "academic-torrents",
    name: "Academic Torrents",
    url_template: "https://academictorrents.com/browse.php?search={query}",
  },
  {
    id: "linuxtracker",
    name: "LinuxTracker",
    url_template: "https://linuxtracker.org/index.php?page=torrents&search={query}",
  },
];
