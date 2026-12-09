import { listen } from "@tauri-apps/api/event";
import { MotionConfig } from "motion/react";
import { useEffect, useState, type ReactNode } from "react";
import { MainContent } from "./app/MainContent";
import { Shell } from "./app/Shell";
import { AddTorrentDialog } from "./components/AddTorrentDialog";
import { BackgroundLayer } from "./components/BackgroundLayer";
import { CreateTorrentDialog } from "./components/CreateTorrentDialog";
import { DetailOverlay } from "./components/DetailOverlay";
import { OnboardingScreen } from "./components/OnboardingScreen";
import { Snackbar } from "./components/Snackbar";
import { TitleBar } from "./components/TitleBar";
import { WebUiLogin } from "./components/WebUiLogin";
import { UNAUTHORIZED_EVENT } from "./lib/auth-token";
import { IS_TAURI } from "./lib/tauri-bridge";
import { useSettingsStore } from "./stores/settings";
import { useTorrentsStore } from "./stores/torrents";
import { useUiStore, type Section } from "./stores/ui";

const TRAY_NAV_SECTIONS: readonly Section[] = ["downloading", "seeding", "settings"];

function App() {
  const initTorrents = useTorrentsStore((s) => s.init);
  const initSettings = useSettingsStore((s) => s.init);
  const settingsLoaded = useSettingsStore((s) => s.loaded);
  const onboardingCompleted = useSettingsStore((s) => s.settings.onboarding_completed);
  const reduceMotion = useSettingsStore((s) => s.settings.reduce_motion);
  const [authenticated, setAuthenticated] = useState(IS_TAURI);

  useEffect(() => {
    if (!authenticated) return;
    void initTorrents();
    void initSettings();
  }, [authenticated, initTorrents, initSettings]);

  useEffect(() => {
    if (!IS_TAURI || !authenticated) return;
    let unlisten: (() => void) | undefined;
    let cancelled = false;
    void listen<string>("tray://navigate", (event) => {
      if ((TRAY_NAV_SECTIONS as string[]).includes(event.payload)) {
        useUiStore.getState().setSection(event.payload as Section);
      }
    }).then((fn) => {
      if (cancelled) fn();
      else unlisten = fn;
    });
    return () => {
      cancelled = true;
      unlisten?.();
    };
  }, [authenticated]);

  useEffect(() => {
    if (IS_TAURI) return;
    function onUnauthorized() {
      setAuthenticated(false);
    }
    window.addEventListener(UNAUTHORIZED_EVENT, onUnauthorized);
    return () => window.removeEventListener(UNAUTHORIZED_EVENT, onUnauthorized);
  }, []);

  let body: ReactNode;
  if (!authenticated) {
    body = <WebUiLogin onAuthenticated={() => setAuthenticated(true)} />;
  } else if (settingsLoaded && !onboardingCompleted) {
    body = (
      <div className="flex h-full flex-col bg-surface-sunken">
        {IS_TAURI && <TitleBar />}
        <div className="min-h-0 flex-1">
          <OnboardingScreen />
        </div>
      </div>
    );
  } else {
    body = (
      <>
        <BackgroundLayer />
        <Shell>
          <MainContent />
        </Shell>
        <DetailOverlay />
        <AddTorrentDialog />
        <CreateTorrentDialog />
        <Snackbar />
      </>
    );
  }

  return <MotionConfig reducedMotion={reduceMotion ? "always" : "never"}>{body}</MotionConfig>;
}

export default App;
