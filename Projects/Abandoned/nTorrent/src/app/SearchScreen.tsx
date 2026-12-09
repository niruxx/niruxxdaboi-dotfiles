import { useState } from "react";
import { Section, Select, SelectItem } from "../components/FormKit";
import { IS_TAURI, openSearchBrowser } from "../lib/tauri-bridge";
import { useSettingsStore } from "../stores/settings";
import { useUiStore } from "../stores/ui";

export function SearchScreen() {
  const settings = useSettingsStore((s) => s.settings);
  const openSettingsTab = useUiStore((s) => s.openSettingsTab);
  const [query, setQuery] = useState("");
  const [activeProviderId, setActiveProviderId] = useState<string | null>(
    settings.search_providers[0]?.id ?? null,
  );

  function runSearch() {
    const provider = settings.search_providers.find((p) => p.id === activeProviderId);
    if (!provider || !query.trim()) return;
    const url = provider.url_template.replace("{query}", encodeURIComponent(query.trim()));
    if (IS_TAURI) {
      void openSearchBrowser(url, `${provider.name} — ${query.trim()}`);
    } else {
      window.open(url, "_blank", "noopener,noreferrer");
    }
  }

  return (
    <div className="mx-auto max-w-2xl space-y-6 pt-6 pb-8">
      <Section title="Search">
        {settings.search_providers.length === 0 ? (
          <p className="text-sm text-ink-muted">
            No sources configured yet.{" "}
            <button
              onClick={() => openSettingsTab("repositories")}
              className="font-medium text-accent-blue-dark hover:underline"
            >
              Add one in Settings → Repositories
            </button>
            .
          </p>
        ) : (
          <div className="flex gap-2">
            <Select value={activeProviderId ?? ""} onChange={setActiveProviderId} className="py-2">
              {settings.search_providers.map((p) => (
                <SelectItem key={p.id} value={p.id}>
                  {p.name}
                </SelectItem>
              ))}
            </Select>
            <input
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              onKeyDown={(e) => e.key === "Enter" && runSearch()}
              placeholder="Search…"
              className="flex-1 rounded-full border border-subtle bg-surface px-4 py-2 text-sm text-ink outline-none focus:border-accent-blue"
            />
            <button
              onClick={runSearch}
              disabled={!query.trim()}
              className="rounded-full bg-accent-blue px-5 py-2 text-sm font-medium text-white hover:opacity-90 disabled:opacity-40"
            >
              Search
            </button>
          </div>
        )}
        <p className="text-xs text-ink-muted">
          {IS_TAURI
            ? "Opens results in a small in-app browser window. Copy magnet links from there and paste them into \"Add torrent\"."
            : "Opens results in a new browser tab. Copy magnet links from there and paste them into \"Add torrent\"."}{" "}
          <button
            onClick={() => openSettingsTab("repositories")}
            className="font-medium text-accent-blue-dark hover:underline"
          >
            Manage sources
          </button>
        </p>
      </Section>
    </div>
  );
}
