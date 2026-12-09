import { AnimatePresence, motion } from "motion/react";
import { ReviewFilesScreen } from "../components/ReviewFilesScreen";
import { TorrentGrid } from "../components/TorrentGrid";
import { useUiStore } from "../stores/ui";
import { NetworkScreen } from "./NetworkScreen";
import { RssScreen } from "./RssScreen";
import { SearchScreen } from "./SearchScreen";
import { SettingsScreen } from "./SettingsScreen";
import { StatsScreen } from "./StatsScreen";

function ActiveScreen() {
  const section = useUiStore((s) => s.section);
  const reviewPreview = useUiStore((s) => s.reviewPreview);

  if (reviewPreview) return <ReviewFilesScreen />;
  if (section === "network") return <NetworkScreen />;
  if (section === "settings") return <SettingsScreen />;
  if (section === "rss") return <RssScreen />;
  if (section === "search") return <SearchScreen />;
  if (section === "stats") return <StatsScreen />;
  return <TorrentGrid />;
}

/** The key that identifies a distinct "page" for the crossfade transition below. */
function useTransitionKey(): string {
  const section = useUiStore((s) => s.section);
  const reviewPreview = useUiStore((s) => s.reviewPreview);
  const labelFilter = useUiStore((s) => s.labelFilter);
  if (reviewPreview) return "review";
  return `${section}:${labelFilter ?? ""}`;
}

export function MainContent() {
  const key = useTransitionKey();

  return (
    <AnimatePresence mode="wait" initial={false}>
      <motion.div
        key={key}
        initial={{ opacity: 0, y: 6 }}
        animate={{ opacity: 1, y: 0 }}
        exit={{ opacity: 0, y: -6 }}
        transition={{ duration: 0.16, ease: [0.2, 0, 0, 1] }}
        className="h-full"
      >
        <ActiveScreen />
      </motion.div>
    </AnimatePresence>
  );
}
