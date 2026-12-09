import { AnimatePresence, motion } from "framer-motion";
import { Home, Trophy } from "lucide-react";
import { useEffect } from "react";
import { audioManager } from "../engine/audio";
import { BS, COLS, NBS, ROWS } from "../engine/constants";
import { THEMES } from "../engine/themes";
import type { UniversalPlayer } from "../engine/types";
import { useUniversalEngine } from "../hooks/useUniversalEngine";
import { useKeyboardControls } from "../hooks/useKeyboardControls";
import type { UniversalSession } from "../net/universal";
import { useSettingsStore } from "../store/settingsStore";
import { GameBackdrop } from "./GameBackdrop";
import { SidePanel, StatPanel } from "./HudPanels";
import { PauseMenu } from "./PauseMenu";

interface UniversalGameProps {
  session: UniversalSession;
  roster: UniversalPlayer[];
  onExitToLobby: () => void;
  onExitToMenu: () => void;
}

export function UniversalGame({ session, roster, onExitToLobby, onExitToMenu }: UniversalGameProps) {
  const themeId = useSettingsStore((s) => s.theme);
  const ghostPiece = useSettingsStore((s) => s.ghostPiece);
  const gridLines = useSettingsStore((s) => s.gridLines);
  const particles = useSettingsStore((s) => s.particles);
  const bgEffects = useSettingsStore((s) => s.bgEffects);
  const theme = THEMES[themeId];

  const {
    canvasRefs,
    registerOppCanvas,
    hud,
    roster: opponents,
    winner,
    paused,
    togglePause,
    engine,
  } = useUniversalEngine({
    session,
    roster,
    theme,
    ghostPiece,
    gridLines,
    particles,
    bgEffects,
    onMatchEnd: () => {},
  });

  useKeyboardControls({ engine, mode: "universal", paused, onTogglePause: togglePause, enabled: !winner });

  useEffect(() => {
    audioManager.playGame();
  }, []);

  const accentRgb = theme.accentRgb;
  const iAmWinner = winner?.peerId === session.id;

  return (
    <div className="fixed inset-0 z-10 flex items-center justify-center overflow-hidden pt-10" style={{ background: "var(--scene-gradient)" }}>
      <GameBackdrop enabled={bgEffects} />

      <AnimatePresence>
        {paused && !winner && <PauseMenu onResume={togglePause} onRestart={() => {}} onMenu={onExitToMenu} canRestart={false} />}
      </AnimatePresence>

      <AnimatePresence>
        {winner && (
          <motion.div
            className="absolute inset-0 z-30 flex items-center justify-center bg-[#030812]/75 backdrop-blur-md"
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
          >
            <motion.div
              className="glass-panel retro-panel flex min-w-[280px] flex-col items-center gap-3 rounded-lg px-11 py-9"
              initial={{ opacity: 0, scale: 0.92, y: 10 }}
              animate={{ opacity: 1, scale: 1, y: 0 }}
              transition={{ type: "spring", stiffness: 340, damping: 28 }}
            >
              <Trophy size={28} className="text-[#ffea00]" style={{ filter: "drop-shadow(0 0 10px rgba(255,234,0,0.6))" }} />
              <h2 className="theme-font-display text-center text-sm font-black tracking-[0.04em] text-white">
                {iAmWinner ? "YOU WIN!" : winner.name ? `${winner.name} WINS` : "ROUND OVER"}
              </h2>
              <motion.button
                whileTap={{ scale: 0.97 }}
                onClick={onExitToLobby}
                className="retro-btn flex items-center gap-1.5 rounded-md bg-[#ffea00] px-5 py-2.5 text-[0.7rem] font-bold tracking-[0.1em] text-[#060608] uppercase"
              >
                <Home size={13} strokeWidth={2.5} /> Back to Lobby
              </motion.button>
            </motion.div>
          </motion.div>
        )}
      </AnimatePresence>

      <div className="relative z-10 flex items-start gap-6">
        <motion.div initial={{ opacity: 0, y: 12 }} animate={{ opacity: 1, y: 0 }} className="flex flex-col items-stretch gap-2.5">
          <div className="flex items-center justify-center gap-2.5">
            <div className="theme-font-display glow-text bg-gradient-to-br from-white to-[rgb(var(--accent-rgb))] bg-clip-text text-sm font-black tracking-[0.06em] text-transparent">
              TETRAPULSE
            </div>
            <div
              className="theme-rounded theme-font-display rounded-sm px-2 py-1 text-[0.42rem] tracking-[0.06em] uppercase"
              style={{ color: "#ffea00", border: "2px solid rgba(255,234,0,0.4)", background: "rgba(255,234,0,0.08)" }}
            >
              UNIVERSAL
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
              <StatPanel label="Lines" value={hud.lines} />
              <StatPanel label="Alive" value={`${opponents.filter((o) => o.alive).length + (hud.dead ? 0 : 1)}/${opponents.length + 1}`} />
            </div>
          </div>

          <div className="text-center text-[0.55rem] leading-[1.9] tracking-[0.07em] text-[#2b3242]">
            ← → move &nbsp;·&nbsp; ↑ / X rotate CW &nbsp;·&nbsp; Z rotate CCW &nbsp;·&nbsp; ↓ soft drop
            <br />
            SPACE hard drop &nbsp;·&nbsp; L-SHIFT hold
          </div>
        </motion.div>

        <motion.div initial={{ opacity: 0, x: 16 }} animate={{ opacity: 1, x: 0 }} className="flex max-w-[460px] flex-wrap content-start gap-3">
          {opponents.map((p) => (
            <div key={p.peerId} className="flex flex-col items-center gap-1">
              <span className="max-w-[140px] truncate text-[0.56rem] font-bold tracking-[0.08em] text-[#8878b8] uppercase" title={p.name}>
                {p.name}
              </span>
              <canvas
                ref={(el) => registerOppCanvas(p.peerId, el)}
                width={COLS * 14}
                height={ROWS * 14}
                className="theme-rounded rounded border-2 border-[rgba(160,80,255,0.25)] shadow-[2px_2px_0_rgba(0,0,0,0.4),0_0_16px_rgba(140,60,255,0.12)]"
                style={{ opacity: p.alive ? 1 : 0.6 }}
              />
              <span className="text-[0.5rem] text-[#5a5f6e] tabular-nums">{p.score.toLocaleString()} pts</span>
            </div>
          ))}
        </motion.div>
      </div>
    </div>
  );
}
