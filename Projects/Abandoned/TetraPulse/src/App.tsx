import { AnimatePresence } from "framer-motion";
import { useEffect, useRef, useState } from "react";
import { BlockRain } from "./components/BlockRain";
import { ChatWidget } from "./components/ChatWidget";
import { GameScreen } from "./components/GameScreen";
import { Landing } from "./components/Landing";
import { MultiplayerLobby } from "./components/MultiplayerLobby";
import { SettingsScreen } from "./components/SettingsScreen";
import { TitleBar } from "./components/TitleBar";
import { UniversalGame } from "./components/UniversalGame";
import { UniversalLobby } from "./components/UniversalLobby";
import { audioManager } from "./engine/audio";
import { applyThemeToDocument, THEMES } from "./engine/themes";
import type { GameMode, UniversalPlayer } from "./engine/types";
import { MultiplayerSession } from "./net/multiplayer";
import { UniversalSession } from "./net/universal";
import { useSettingsStore } from "./store/settingsStore";
import { useUserStore } from "./store/userStore";

type Screen = "landing" | "lobby" | "settings" | "game" | "universal-lobby" | "universal-game";

export default function App() {
  const themeId = useSettingsStore((s) => s.theme);
  const musicVolume = useSettingsStore((s) => s.musicVolume);
  const sfxVolume = useSettingsStore((s) => s.sfxVolume);
  const username = useUserStore((s) => s.username);
  const setUsername = useUserStore((s) => s.setUsername);

  const [screen, setScreen] = useState<Screen>("landing");
  const [gameMode, setGameMode] = useState<GameMode>("zen");
  const [universalRoster, setUniversalRoster] = useState<UniversalPlayer[]>([]);
  const mpSessionRef = useRef<MultiplayerSession | null>(null);
  const universalSessionRef = useRef<UniversalSession | null>(null);

  const theme = THEMES[themeId];

  useEffect(() => {
    applyThemeToDocument(themeId);
  }, [themeId]);

  useEffect(() => {
    audioManager.setMusicVolume(musicVolume);
  }, [musicVolume]);

  useEffect(() => {
    audioManager.setSfxVolume(sfxVolume);
  }, [sfxVolume]);

  useEffect(() => {
    universalSessionRef.current?.setUsername(username);
  }, [username]);

  useEffect(() => {
    function unlock() {
      audioManager.unlock();
    }
    document.addEventListener("pointerdown", unlock, { once: true });
    document.addEventListener("keydown", unlock, { once: true });
    return () => {
      document.removeEventListener("pointerdown", unlock);
      document.removeEventListener("keydown", unlock);
    };
  }, []);

  useEffect(() => {
    if (screen !== "game" && screen !== "universal-game") audioManager.playMenu();
  }, [screen]);

  function startSingleplayer(mode: "zen" | "competitive") {
    setGameMode(mode);
    setScreen("game");
  }

  function startMultiplayer(session: MultiplayerSession) {
    mpSessionRef.current = session;
    setGameMode("multi");
    setScreen("game");
  }

  function exitToMenu() {
    mpSessionRef.current?.cleanup();
    mpSessionRef.current = null;
    setScreen("landing");
  }

  function openUniversal() {
    if (!universalSessionRef.current) {
      universalSessionRef.current = new UniversalSession(
        {
          onStatusChange: () => {},
          onRoster: () => {},
          onMatchStart: () => {},
          onOpponentState: () => {},
          onOpponentEliminated: () => {},
          onGarbageReceived: () => {},
          onMatchEnd: () => {},
        },
        username,
      );
      // UniversalLobby's mount effect binds the real callbacks and calls session.start()
      // itself, so networking never begins before something is listening for the roster.
    }
    setScreen("universal-lobby");
  }

  function startUniversalMatch(roster: UniversalPlayer[]) {
    setUniversalRoster(roster);
    setScreen("universal-game");
  }

  function exitUniversalToMenu() {
    universalSessionRef.current?.destroy();
    universalSessionRef.current = null;
    setScreen("landing");
  }

  return (
    <div className="relative h-full w-full">
      <TitleBar
        showMenuControls={screen !== "game" && screen !== "universal-game"}
        onOpenSettings={() => setScreen("settings")}
        username={username}
        onUsernameChange={setUsername}
      />
      <BlockRain theme={theme} />
      <div
        className="pointer-events-none fixed inset-0 z-0"
        style={{ background: "radial-gradient(ellipse 60% 50% at 50% 50%, rgba(var(--accent-rgb),0.07) 0%, transparent 70%)" }}
      />

      <AnimatePresence mode="wait">
        {screen === "landing" && (
          <Landing key="landing" onStartMode={startSingleplayer} onOpenMultiplayer={() => setScreen("lobby")} onOpenUniversal={openUniversal} />
        )}
        {screen === "settings" && <SettingsScreen key="settings" onBack={() => setScreen("landing")} />}
        {screen === "lobby" && <MultiplayerLobby key="lobby" onBack={() => setScreen("landing")} onStartGame={startMultiplayer} />}
        {screen === "game" && <GameScreen key="game" mode={gameMode} mpSession={mpSessionRef.current} onExitToMenu={exitToMenu} />}
        {screen === "universal-lobby" && universalSessionRef.current && (
          <UniversalLobby
            key="universal-lobby"
            session={universalSessionRef.current}
            onBack={exitUniversalToMenu}
            onMatchStart={startUniversalMatch}
          />
        )}
        {screen === "universal-game" && universalSessionRef.current && (
          <UniversalGame
            key="universal-game"
            session={universalSessionRef.current}
            roster={universalRoster}
            onExitToLobby={() => setScreen("universal-lobby")}
            onExitToMenu={exitUniversalToMenu}
          />
        )}
      </AnimatePresence>

      <ChatWidget />

      <footer className="pointer-events-none fixed right-0 bottom-5 left-0 z-[2] text-center text-[0.7rem] tracking-[0.1em] text-[#18181a]">
        © 2026 TetraPulse
      </footer>
    </div>
  );
}
