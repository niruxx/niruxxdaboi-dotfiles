import { AnimatePresence, motion } from "framer-motion";
import { useEffect } from "react";
import { Home, RotateCcw } from "lucide-react";
import { BS, BS_OPP, COLS, NBS, ROWS } from "../engine/constants";
import { audioManager } from "../engine/audio";
import { THEMES } from "../engine/themes";
import type { GameMode } from "../engine/types";
import { useGameEngine } from "../hooks/useGameEngine";
import { useKeyboardControls } from "../hooks/useKeyboardControls";
import type { MultiplayerSession } from "../net/multiplayer";
import { useSettingsStore } from "../store/settingsStore";
import { GameBackdrop } from "./GameBackdrop";
import { SidePanel, StatPanel } from "./HudPanels";
import { PauseMenu } from "./PauseMenu";

interface GameScreenProps {
  mode: GameMode;
  mpSession: MultiplayerSession | null;
  onExitToMenu: () => void;
}

const MODE_LABEL: Record<GameMode, string> = { zen: "ZEN", competitive: "COMP", multi: "MULTI", universal: "UNIVERSAL" };
const MODE_COLOR: Record<GameMode, string> = {
  zen: "var(--cyan, #00e5ff)",
  competitive: "#ff7040",
  multi: "#b060ff",
  universal: "#ffea00",
};

export function GameScreen({ mode, mpSession, onExitToMenu }: GameScreenProps) {
  const themeId = useSettingsStore((s) => s.theme);
  const ghostPiece = useSettingsStore((s) => s.ghostPiece);
  const gridLines = useSettingsStore((s) => s.gridLines);
  const particles = useSettingsStore((s) => s.particles);
  const bgEffects = useSettingsStore((s) => s.bgEffects);
  const theme = THEMES[themeId];

  const { canvasRefs, hud, paused, togglePause, restart, engine } = useGameEngine({
    mode,
    theme,
    ghostPiece,
    gridLines,
    particles,
    bgEffects,
    mpSession,
  });

  useKeyboardControls({ engine, mode, paused, onTogglePause: togglePause, enabled: true });

  useEffect(() => {
    audioManager.playGame();
  }, []);

  const accentRgb = theme.accentRgb;
  const badgeColor = MODE_COLOR[mode];
  const showRestartUi = hud.dead && mode !== "multi";
  const showMenuUi = hud.dead;

  return (
    <div className="fixed inset-0 z-10 flex items-center justify-center overflow-hidden pt-10" style={{ background: "var(--scene-gradient)" }}>
      <GameBackdrop enabled={bgEffects} />

      <AnimatePresence>
        {paused && <PauseMenu onResume={togglePause} onRestart={restart} onMenu={onExitToMenu} canRestart={mode !== "multi"} />}
      </AnimatePresence>

      <div className="relative z-10 flex items-center gap-6">
        {mode === "multi" && (
          <motion.div
            initial={{ opacity: 0, x: -16 }}
            animate={{ opacity: 1, x: 0 }}
            className="flex flex-col items-center gap-2"
          >
            <div className="text-[0.58rem] font-bold tracking-[0.2em] text-[#b878ff] uppercase" style={{ textShadow: "0 0 10px rgba(140,80,255,.5)" }}>
              Opponent
            </div>
            <canvas
              ref={canvasRefs.oppBoard}
              width={COLS * BS_OPP}
              height={ROWS * BS_OPP}
              className="theme-rounded rounded border-2 border-[rgba(160,80,255,0.25)] shadow-[2px_2px_0_rgba(0,0,0,0.4),0_0_16px_rgba(140,60,255,0.12)]"
            />
            <div className="text-center text-[0.58rem] font-bold tracking-[0.12em] text-[#5a5f6e] uppercase">Score</div>
            <div className="text-center text-base font-bold text-white/55" style={{ textShadow: "0 0 12px rgba(140,80,255,.3)" }}>
              {hud.oppScore.toLocaleString()}
            </div>
            <div className="mt-0.5 text-center text-[0.58rem] font-bold tracking-[0.12em] text-[#5a5f6e] uppercase">Lines</div>
            <div className="text-center text-base font-bold text-white/55" style={{ textShadow: "0 0 12px rgba(140,80,255,.3)" }}>
              {hud.oppLines}
            </div>
            <div
              className="min-h-[1rem] text-center text-[0.6rem] tracking-[0.08em]"
              style={hud.oppStatus ? { color: "#ff4060", textShadow: "0 0 8px rgba(255,60,80,.5)" } : { color: "#445" }}
            >
              {hud.oppStatus}
            </div>
          </motion.div>
        )}

        <motion.div initial={{ opacity: 0, y: 12 }} animate={{ opacity: 1, y: 0 }} className="flex flex-col items-stretch gap-2.5">
          <div className="flex items-center justify-center gap-2.5">
            <div className="theme-font-display glow-text bg-gradient-to-br from-white to-[rgb(var(--accent-rgb))] bg-clip-text text-sm font-black tracking-[0.06em] text-transparent">
              TETRAPULSE
            </div>
            <div
              className="theme-rounded theme-font-display rounded-sm px-2 py-1 text-[0.42rem] tracking-[0.06em] uppercase"
              style={{ color: badgeColor, border: `2px solid ${badgeColor}66`, background: `${badgeColor}14` }}
            >
              {MODE_LABEL[mode]}
            </div>
          </div>

          <div className="flex items-start gap-4">
            <canvas
              ref={canvasRefs.board}
              width={COLS * BS}
              height={ROWS * BS}
              className="theme-rounded block shrink-0 rounded-md border-2 transition-colors duration-500"
              style={{
                borderColor: `rgba(${accentRgb},0.3)`,
                boxShadow: `3px 3px 0 rgba(0,0,0,0.4), 0 0 28px rgba(${accentRgb},0.14), 0 0 60px rgba(${accentRgb},0.08)`,
              }}
            />
            <div className="flex w-[140px] shrink-0 flex-col gap-2.5">
              <SidePanel label="Hold ⇧L-Shift">
                <canvas ref={canvasRefs.hold} width={NBS * 4} height={NBS * 4} className="block" />
              </SidePanel>
              <SidePanel label="Next">
                <canvas ref={canvasRefs.next} width={NBS * 4} height={NBS * 4} className="block" />
              </SidePanel>
              <StatPanel label="Score" value={hud.score.toLocaleString()} />
              <StatPanel label="Level" value={hud.level} />
              <StatPanel label="Lines" value={hud.lines} />
            </div>
          </div>

          <div className="text-center text-[0.55rem] leading-[1.9] tracking-[0.07em] text-[#2b3242]">
            ← → move &nbsp;·&nbsp; ↑ / X rotate CW &nbsp;·&nbsp; Z rotate CCW &nbsp;·&nbsp; ↓ soft drop
            <br />
            SPACE hard drop &nbsp;·&nbsp; L-SHIFT hold &nbsp;·&nbsp; ESC pause {mode !== "multi" && <>&nbsp;·&nbsp; R restart</>}
          </div>

          <AnimatePresence>
            {showMenuUi && (
              <motion.div
                initial={{ opacity: 0, y: 8 }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0, y: 8 }}
                className="flex items-center justify-center gap-2.5"
              >
                {showRestartUi && (
                  <motion.button
                    whileTap={{ scale: 0.97 }}
                    onClick={restart}
                    className="retro-btn flex items-center gap-1.5 rounded-md bg-[rgb(var(--accent-rgb))] px-4 py-2 text-[0.68rem] font-bold tracking-[0.1em] text-[#060608] uppercase"
                  >
                    <RotateCcw size={13} strokeWidth={2.5} /> Restart
                  </motion.button>
                )}
                <motion.button
                  whileTap={{ scale: 0.97 }}
                  onClick={onExitToMenu}
                  className="retro-btn flex items-center gap-1.5 rounded-md border border-white/10 bg-white/[0.06] px-4 py-2 text-[0.68rem] font-bold tracking-[0.1em] text-white uppercase transition-colors hover:border-white/20"
                >
                  <Home size={13} strokeWidth={2.5} /> Main Menu
                </motion.button>
              </motion.div>
            )}
          </AnimatePresence>
        </motion.div>
      </div>
    </div>
  );
}
