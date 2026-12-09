import { useEffect, useRef, useState } from "react";
import { audioManager } from "../engine/audio";
import { BS, COLS, ROWS } from "../engine/constants";
import { ParticleSystem } from "../engine/particles";
import { createBoardShineState, drawBoardShine, drawPreview, renderBoard, renderOpponentBoard } from "../engine/render";
import { TetrisEngine } from "../engine/tetris";
import type { Board, PieceType, ThemeDef, UniversalPlayer, WireCurPiece } from "../engine/types";
import type { UniversalSession } from "../net/universal";

export interface UniversalOpponentView {
  peerId: string;
  name: string;
  score: number;
  lines: number;
  alive: boolean;
}

export interface UniversalHud {
  score: number;
  level: number;
  lines: number;
  holdType: PieceType | null;
  canHold: boolean;
  nextType: PieceType | null;
  dead: boolean;
}

const INITIAL_HUD: UniversalHud = {
  score: 0,
  level: 1,
  lines: 0,
  holdType: null,
  canHold: true,
  nextType: null,
  dead: false,
};

export interface UseUniversalEngineOptions {
  session: UniversalSession;
  roster: UniversalPlayer[];
  theme: ThemeDef;
  ghostPiece: boolean;
  gridLines: boolean;
  particles: boolean;
  bgEffects: boolean;
  onMatchEnd: (winnerPeerId: string | null, winnerName: string | null) => void;
}

export function useUniversalEngine(options: UseUniversalEngineOptions) {
  const boardRef = useRef<HTMLCanvasElement>(null);
  const nextRef = useRef<HTMLCanvasElement>(null);
  const holdRef = useRef<HTMLCanvasElement>(null);
  const oppCanvasesRef = useRef(new Map<string, HTMLCanvasElement>());

  const [hud, setHud] = useState<UniversalHud>(INITIAL_HUD);
  const [paused, setPaused] = useState(false);
  const [roster, setRoster] = useState<UniversalOpponentView[]>(() =>
    options.roster.filter((p) => p.peerId !== options.session.id).map((p) => ({ peerId: p.peerId, name: p.name, score: 0, lines: 0, alive: true })),
  );
  const [winner, setWinner] = useState<{ peerId: string | null; name: string | null } | null>(null);

  const themeRef = useRef(options.theme);
  themeRef.current = options.theme;
  const visualRef = useRef({ ghostPiece: options.ghostPiece, gridLines: options.gridLines });
  visualRef.current = { ghostPiece: options.ghostPiece, gridLines: options.gridLines };
  const bgEffectsRef = useRef(options.bgEffects);
  bgEffectsRef.current = options.bgEffects;
  const sessionRef = useRef(options.session);
  sessionRef.current = options.session;
  const onMatchEndRef = useRef(options.onMatchEnd);
  onMatchEndRef.current = options.onMatchEnd;

  const opponentBoardsRef = useRef(new Map<string, { board: Board | null; cur: WireCurPiece | null; alive: boolean }>());
  const hasSentEliminatedRef = useRef(false);

  const particleSystemRef = useRef<ParticleSystem | null>(null);
  if (!particleSystemRef.current) particleSystemRef.current = new ParticleSystem();
  particleSystemRef.current.enabled = options.particles;

  const shineStateRef = useRef(createBoardShineState());

  const engineRef = useRef<TetrisEngine | null>(null);
  if (!engineRef.current) {
    engineRef.current = new TetrisEngine({
      getPieceColor: (type) => themeRef.current.pieces[type],
      onSfx: (path, vol) => audioManager.sfx(path, vol),
      onLockParticles: (m, px, py, color) => particleSystemRef.current?.addLockParticles(m, px, py, color),
      onLineClearParticles: (rows, rowColors) => particleSystemRef.current?.addLineClearParticles(rows, rowColors),
      onRipple: (x, y, color) => particleSystemRef.current?.addRipple(x, y, color),
      onRandomFX: () => particleSystemRef.current?.addRandomBoardFX(COLS * BS, ROWS * BS),
      onSyncState: (payload) => sessionRef.current.sendState(payload.board, payload.cur, payload.score, payload.lines),
      onSendGarbage: (count, holeCol) => {
        const aliveTargets = Array.from(opponentBoardsRef.current.entries()).filter(([, o]) => o.alive);
        if (!aliveTargets.length) return;
        const [targetId] = aliveTargets[(Math.random() * aliveTargets.length) | 0];
        sessionRef.current.sendGarbage(targetId, count, holeCol);
      },
    });
    engineRef.current.restart("universal");
  }

  // Wire the (already-connected) session's callbacks to this round for as long as this screen is mounted.
  useEffect(() => {
    const session = options.session;
    session.setCallbacks({
      onStatusChange: () => {},
      onRoster: () => {},
      onMatchStart: () => {},
      onOpponentState: (peerId, board, cur, score, lines) => {
        const existing = opponentBoardsRef.current.get(peerId);
        opponentBoardsRef.current.set(peerId, { board, cur, alive: existing?.alive ?? true });
        setRoster((r) => r.map((p) => (p.peerId === peerId ? { ...p, score, lines } : p)));
      },
      onOpponentEliminated: (peerId) => {
        const existing = opponentBoardsRef.current.get(peerId);
        opponentBoardsRef.current.set(peerId, { board: existing?.board ?? null, cur: null, alive: false });
        setRoster((r) => r.map((p) => (p.peerId === peerId ? { ...p, alive: false } : p)));
      },
      onGarbageReceived: (count, holeCol) => engineRef.current?.receiveGarbage(count, holeCol),
      onMatchEnd: (winnerPeerId, winnerName) => {
        setWinner({ peerId: winnerPeerId, name: winnerName });
        onMatchEndRef.current(winnerPeerId, winnerName);
      },
    });
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [options.session]);

  function registerOppCanvas(peerId: string, el: HTMLCanvasElement | null) {
    if (el) oppCanvasesRef.current.set(peerId, el);
    else oppCanvasesRef.current.delete(peerId);
  }

  function togglePause() {
    setPaused((p) => {
      const next = !p;
      if (engineRef.current) engineRef.current.paused = next;
      if (next) audioManager.playMenu();
      else audioManager.playGame();
      return next;
    });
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

      if (engine.dead && !hasSentEliminatedRef.current) {
        hasSentEliminatedRef.current = true;
        sessionRef.current.sendEliminated();
      }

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

      for (const [peerId, canvasEl] of oppCanvasesRef.current) {
        const octx = canvasEl.getContext("2d");
        const opp = opponentBoardsRef.current.get(peerId);
        if (octx) renderOpponentBoard(octx, canvasEl, { board: opp?.board ?? null, cur: opp?.cur ?? null, dead: !(opp?.alive ?? true) }, "OUT", "#ff6060");
      }

      const nextHud: UniversalHud = {
        score: engine.score,
        level: engine.level,
        lines: engine.lines,
        holdType: engine.held,
        canHold: engine.canHold,
        nextType: engine.nxt?.type ?? null,
        dead: engine.dead,
      };
      if (
        lastHud.score !== nextHud.score ||
        lastHud.level !== nextHud.level ||
        lastHud.lines !== nextHud.lines ||
        lastHud.holdType !== nextHud.holdType ||
        lastHud.canHold !== nextHud.canHold ||
        lastHud.nextType !== nextHud.nextType ||
        lastHud.dead !== nextHud.dead
      ) {
        lastHud = nextHud;
        setHud(nextHud);
      }
    }
    raf = requestAnimationFrame(loop);
    return () => cancelAnimationFrame(raf);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  return {
    canvasRefs: { board: boardRef, next: nextRef, hold: holdRef },
    registerOppCanvas,
    hud,
    roster,
    winner,
    paused,
    togglePause,
    engine: engineRef.current,
  };
}
