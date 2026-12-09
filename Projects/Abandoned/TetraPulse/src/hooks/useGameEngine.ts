import { useEffect, useRef, useState } from "react";
import { audioManager } from "../engine/audio";
import { BS, COLS, ROWS } from "../engine/constants";
import { ParticleSystem } from "../engine/particles";
import {
  createBoardShineState,
  drawBoardShine,
  drawPreview,
  renderBoard,
  renderOpponentBoard,
  type OpponentState,
} from "../engine/render";
import { TetrisEngine } from "../engine/tetris";
import type { GameMode, PieceType, ThemeDef } from "../engine/types";
import type { MultiplayerSession } from "../net/multiplayer";

export interface GameHud {
  score: number;
  level: number;
  lines: number;
  holdType: PieceType | null;
  canHold: boolean;
  nextType: PieceType | null;
  dead: boolean;
  mpWinState: "win" | "lose" | null;
  oppScore: number;
  oppLines: number;
  oppStatus: string;
}

const INITIAL_HUD: GameHud = {
  score: 0,
  level: 1,
  lines: 0,
  holdType: null,
  canHold: true,
  nextType: null,
  dead: false,
  mpWinState: null,
  oppScore: 0,
  oppLines: 0,
  oppStatus: "",
};

export interface UseGameEngineOptions {
  mode: GameMode;
  theme: ThemeDef;
  ghostPiece: boolean;
  gridLines: boolean;
  particles: boolean;
  bgEffects: boolean;
  mpSession: MultiplayerSession | null;
}

function hudEqual(a: GameHud, b: GameHud): boolean {
  return (
    a.score === b.score &&
    a.level === b.level &&
    a.lines === b.lines &&
    a.holdType === b.holdType &&
    a.canHold === b.canHold &&
    a.nextType === b.nextType &&
    a.dead === b.dead &&
    a.mpWinState === b.mpWinState &&
    a.oppScore === b.oppScore &&
    a.oppLines === b.oppLines &&
    a.oppStatus === b.oppStatus
  );
}

export function useGameEngine(options: UseGameEngineOptions) {
  const boardRef = useRef<HTMLCanvasElement>(null);
  const nextRef = useRef<HTMLCanvasElement>(null);
  const holdRef = useRef<HTMLCanvasElement>(null);
  const oppBoardRef = useRef<HTMLCanvasElement>(null);

  const [hud, setHud] = useState<GameHud>(INITIAL_HUD);
  const [paused, setPaused] = useState(false);

  const themeRef = useRef(options.theme);
  themeRef.current = options.theme;
  const visualRef = useRef({ ghostPiece: options.ghostPiece, gridLines: options.gridLines });
  visualRef.current = { ghostPiece: options.ghostPiece, gridLines: options.gridLines };
  const bgEffectsRef = useRef(options.bgEffects);
  bgEffectsRef.current = options.bgEffects;
  const mpSessionRef = useRef(options.mpSession);
  mpSessionRef.current = options.mpSession;
  const pausedRef = useRef(paused);
  pausedRef.current = paused;

  const particleSystemRef = useRef<ParticleSystem | null>(null);
  if (!particleSystemRef.current) particleSystemRef.current = new ParticleSystem();
  particleSystemRef.current.enabled = options.particles;

  const shineStateRef = useRef(createBoardShineState());
  const oppStateRef = useRef<OpponentState>({ board: null, cur: null, dead: false });

  const engineRef = useRef<TetrisEngine | null>(null);
  if (!engineRef.current) {
    engineRef.current = new TetrisEngine({
      getPieceColor: (type) => themeRef.current.pieces[type],
      onSfx: (path, vol) => audioManager.sfx(path, vol),
      onLockParticles: (m, px, py, color) => particleSystemRef.current?.addLockParticles(m, px, py, color),
      onLineClearParticles: (rows, rowColors) => particleSystemRef.current?.addLineClearParticles(rows, rowColors),
      onRipple: (x, y, color) => particleSystemRef.current?.addRipple(x, y, color),
      onRandomFX: () => particleSystemRef.current?.addRandomBoardFX(COLS * BS, ROWS * BS),
      onSyncState: (payload) => mpSessionRef.current?.send({ type: "state", ...payload }),
      onSendGarbage: (count, holeCol) => mpSessionRef.current?.send({ type: "garbage", count, holeCol }),
      onSendGameOver: () => mpSessionRef.current?.send({ type: "gameover" }),
    });
    engineRef.current.restart(options.mode);
  }

  // Restart whenever the game mode changes (e.g. re-entering from the menu in a new mode).
  const lastModeRef = useRef(options.mode);
  useEffect(() => {
    if (lastModeRef.current !== options.mode) {
      lastModeRef.current = options.mode;
      engineRef.current?.restart(options.mode);
      particleSystemRef.current?.clear();
    }
  }, [options.mode]);

  // Wire multiplayer message routing for the duration this screen is mounted.
  useEffect(() => {
    const session = options.mpSession;
    if (options.mode !== "multi" || !session) return;
    session.setCallbacks({
      onData: (msg) => {
        const engine = engineRef.current;
        if (!engine) return;
        if (msg.type === "state") {
          oppStateRef.current = { board: msg.board, cur: msg.cur, dead: oppStateRef.current.dead };
          setHud((h) => ({ ...h, oppScore: msg.score, oppLines: msg.lines }));
        } else if (msg.type === "garbage") {
          engine.receiveGarbage(msg.count, msg.holeCol);
        } else if (msg.type === "gameover") {
          oppStateRef.current = { ...oppStateRef.current, dead: true };
          engine.registerOpponentDefeat();
          setHud((h) => ({ ...h, oppStatus: "OPPONENT LOST" }));
        }
      },
    });
  }, [options.mode, options.mpSession]);

  function togglePause() {
    setPaused((p) => {
      const next = !p;
      if (engineRef.current) engineRef.current.paused = next;
      if (next) audioManager.playMenu();
      else audioManager.playGame();
      return next;
    });
  }

  function restart() {
    engineRef.current?.restart(options.mode);
    particleSystemRef.current?.clear();
    oppStateRef.current = { board: null, cur: null, dead: false };
    setHud(INITIAL_HUD);
    setPaused(false);
  }

  // ── Main render loop ──
  useEffect(() => {
    let raf = 0;
    let lastT = 0;
    let lastHud = INITIAL_HUD;

    function loop(ts: number) {
      raf = requestAnimationFrame(loop);
      if (lastT === 0) lastT = ts;
      const dt = Math.min(ts - lastT, 100);
      lastT = ts;

      const engine = engineRef.current!;
      engine.tick(dt);

      const boardEl = boardRef.current;
      if (boardEl) {
        const ctx = boardEl.getContext("2d");
        if (ctx) {
          renderBoard(ctx, boardEl, engine, themeRef.current, visualRef.current);
          particleSystemRef.current?.draw(ctx);
          drawBoardShine(ctx, shineStateRef.current, dt, boardEl.width, boardEl.height, bgEffectsRef.current);
        }
      }

      const nextEl = nextRef.current;
      if (nextEl) {
        const nctx = nextEl.getContext("2d");
        if (nctx) drawPreview(nctx, nextEl, engine.nxt?.type ?? null, engine.nxt ? themeRef.current.pieces[engine.nxt.type] : null, false);
      }
      const holdEl = holdRef.current;
      if (holdEl) {
        const hctx = holdEl.getContext("2d");
        if (hctx) drawPreview(hctx, holdEl, engine.held, engine.held ? themeRef.current.pieces[engine.held] : null, !engine.canHold);
      }

      if (options.mode === "multi") {
        const oppEl = oppBoardRef.current;
        if (oppEl) {
          const octx = oppEl.getContext("2d");
          if (octx) renderOpponentBoard(octx, oppEl, oppStateRef.current);
        }
      }

      const nextHud: GameHud = {
        score: engine.score,
        level: engine.level,
        lines: engine.lines,
        holdType: engine.held,
        canHold: engine.canHold,
        nextType: engine.nxt?.type ?? null,
        dead: engine.dead,
        mpWinState: engine.mpWinState,
        oppScore: lastHud.oppScore,
        oppLines: lastHud.oppLines,
        oppStatus: lastHud.oppStatus,
      };
      if (!hudEqual(lastHud, nextHud)) {
        lastHud = nextHud;
        setHud((h) => ({ ...nextHud, oppScore: h.oppScore, oppLines: h.oppLines, oppStatus: h.oppStatus }));
      }
    }
    raf = requestAnimationFrame(loop);
    return () => {
      cancelAnimationFrame(raf);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [options.mode]);

  return {
    canvasRefs: { board: boardRef, next: nextRef, hold: holdRef, oppBoard: oppBoardRef },
    hud,
    paused,
    togglePause,
    restart,
    engine: engineRef.current,
  };
}
