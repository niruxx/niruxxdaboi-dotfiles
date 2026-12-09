import {
  ARR,
  BS,
  COLS,
  DAS,
  FLASH_MS,
  FLASH_PHASES,
  GARBAGE_COLOR,
  LOCK_DELAY,
  MP_SYNC_MS,
  NORMAL_LINE_POINTS,
  PIECE_SHAPES,
  PIECE_TYPES,
  ROWS,
  SOFT_DROP_RATE,
  TSPIN_GARBAGE,
  TSPIN_LINE_POINTS,
  TSPIN_NAMES,
} from "./constants";
import type { Board, Cell, GameMode, Matrix, Piece, PieceType, WireCurPiece } from "./types";

export interface Notif {
  text: string;
  color: string;
  timer: number;
}

export interface TetrisEngineHandlers {
  getPieceColor: (type: PieceType) => string;
  onSfx?: (path: string, vol?: number) => void;
  onLockParticles?: (m: Matrix, px: number, py: number, color: string) => void;
  onLineClearParticles?: (rows: number[], rowColors: Cell[][]) => void;
  onRipple?: (x: number, y: number, color: string) => void;
  onRandomFX?: () => void;
  onSyncState?: (payload: { board: Board; cur: WireCurPiece | null; score: number; lines: number; level: number }) => void;
  onSendGarbage?: (count: number, holeCol: number) => void;
  onSendGameOver?: () => void;
}

function shuffle<T>(arr: T[]): T[] {
  for (let i = arr.length - 1; i > 0; i--) {
    const j = (Math.random() * (i + 1)) | 0;
    [arr[i], arr[j]] = [arr[j], arr[i]];
  }
  return arr;
}

function cloneMatrix(m: Matrix): Matrix {
  return m.map((row) => [...row]);
}

function rotateCW(m: Matrix): Matrix {
  const R = m.length,
    C = m[0].length;
  const o: Matrix = Array.from({ length: C }, () => Array(R).fill(0));
  for (let r = 0; r < R; r++) for (let c = 0; c < C; c++) o[c][R - 1 - r] = m[r][c];
  return o;
}

function rotateCCW(m: Matrix): Matrix {
  const R = m.length,
    C = m[0].length;
  const o: Matrix = Array.from({ length: C }, () => Array(R).fill(0));
  for (let r = 0; r < R; r++) for (let c = 0; c < C; c++) o[C - 1 - c][r] = m[r][c];
  return o;
}

export class TetrisEngine {
  // ── Public state (read directly by the renderer each frame) ──
  board: Board = [];
  cur!: Piece;
  nxt!: Piece;
  held: PieceType | null = null;
  canHold = true;
  score = 0;
  level = 1;
  lines = 0;
  dead = false;
  paused = false;
  flashRows: number[] | null = null;
  flashPhase = 0;
  notif: Notif | null = null;
  boardGlow = 0;
  boardGlowColor = "#00e5ff";
  mpWinState: "win" | "lose" | null = null;
  gameMode: GameMode = "zen";

  // ── Internal timers ──
  private bag: PieceType[] = [];
  private dropT = 0;
  private dropI = 680;
  private lockTimer = 0;
  private softDropTimer = 0;
  private flashTimer = 0;
  private lastWasRotation = false;
  private pendingTspin = false;
  private keys = new Set<string>();
  private dasLeft = 0;
  private dasRight = 0;
  private arrLeft = 0;
  private arrRight = 0;
  private mpSyncTimer = 0;
  private randFXTimer = 0;
  private randFXInterval = 3000 + Math.random() * 4000;

  constructor(private handlers: TetrisEngineHandlers) {
    this.restart("zen");
  }

  restart(mode: GameMode = this.gameMode) {
    this.gameMode = mode;
    this.board = Array.from({ length: ROWS }, () => Array(COLS).fill(null) as Cell[]);
    this.bag = [];
    this.cur = this.spawn(this.fromBag());
    this.nxt = this.spawn(this.fromBag());
    this.held = null;
    this.canHold = true;
    this.score = 0;
    this.level = 1;
    this.lines = 0;
    this.dropT = 0;
    this.lockTimer = 0;
    this.softDropTimer = 0;
    this.dropI = mode === "zen" ? 680 : 800;
    this.dead = false;
    this.paused = false;
    this.flashRows = null;
    this.flashPhase = 0;
    this.flashTimer = 0;
    this.lastWasRotation = false;
    this.pendingTspin = false;
    this.notif = null;
    this.dasLeft = 0;
    this.dasRight = 0;
    this.arrLeft = 0;
    this.arrRight = 0;
    this.boardGlow = 0;
    this.randFXTimer = 0;
    this.randFXInterval = 2500 + Math.random() * 4500;
    this.mpSyncTimer = 0;
    this.mpWinState = null;
    this.keys.clear();
  }

  // ── Continuous key state (DAS/ARR/soft-drop) ──
  setKeyDown(key: string) {
    this.keys.add(key);
  }
  setKeyUp(key: string) {
    this.keys.delete(key);
    if (key === "ArrowLeft") {
      this.dasLeft = 0;
      this.arrLeft = 0;
    }
    if (key === "ArrowRight") {
      this.dasRight = 0;
      this.arrRight = 0;
    }
    if (key === "ArrowDown") this.softDropTimer = 0;
  }
  clearKeys() {
    this.keys.clear();
    this.dasLeft = this.dasRight = this.arrLeft = this.arrRight = this.softDropTimer = 0;
  }

  // ── Discrete actions ──
  stepLeft() {
    if (this.dead || this.paused || this.flashRows) return;
    if (this.valid(this.cur.m, this.cur.x - 1, this.cur.y)) {
      this.cur.x--;
      this.lastWasRotation = false;
      this.lockTimer = 0;
    }
    this.dasLeft = this.dasRight = this.arrLeft = this.arrRight = 0;
  }
  stepRight() {
    if (this.dead || this.paused || this.flashRows) return;
    if (this.valid(this.cur.m, this.cur.x + 1, this.cur.y)) {
      this.cur.x++;
      this.lastWasRotation = false;
      this.lockTimer = 0;
    }
    this.dasLeft = this.dasRight = this.arrLeft = this.arrRight = 0;
  }
  stepDown() {
    if (this.dead || this.paused || this.flashRows) return;
    this.lastWasRotation = false;
    if (this.valid(this.cur.m, this.cur.x, this.cur.y + 1)) {
      this.cur.y++;
      this.score++;
      this.dropT = 0;
      this.lockTimer = 0;
    }
    this.softDropTimer = 0;
  }
  rotateCW() {
    if (this.dead || this.paused || this.flashRows) return;
    this.tryRotate(1);
  }
  rotateCCW() {
    if (this.dead || this.paused || this.flashRows) return;
    this.tryRotate(-1);
  }
  hardDrop() {
    if (this.dead || this.paused || this.flashRows) return;
    const gy = this.ghostY();
    this.score += (gy - this.cur.y) * 2;
    this.cur.y = gy;
    this.lock();
  }
  hold() {
    if (this.dead || this.paused || this.flashRows) return;
    if (!this.canHold) return;
    this.canHold = false;
    this.lastWasRotation = false;
    this.lockTimer = 0;
    const prev = this.held;
    this.held = this.cur.type;
    this.cur = prev ? this.spawn(prev) : this.nxt;
    if (!prev) this.nxt = this.spawn(this.fromBag());
    if (!this.valid(this.cur.m, this.cur.x, this.cur.y)) this.die();
    this.dropT = 0;
  }

  // ── Multiplayer inbound ──
  receiveGarbage(count: number, holeCol: number) {
    for (let i = 0; i < count; i++) {
      this.board.shift();
      const row: Cell[] = Array(COLS).fill(GARBAGE_COLOR);
      row[holeCol % COLS] = null;
      this.board.push(row);
    }
    if (!this.valid(this.cur.m, this.cur.x, this.cur.y)) this.die();
  }
  registerOpponentDefeat() {
    if (this.mpWinState === null) this.mpWinState = "win";
    this.dead = true;
  }

  ghostY(): number {
    let g = this.cur.y;
    while (this.valid(this.cur.m, this.cur.x, g + 1)) g++;
    return g;
  }

  private die() {
    if (this.dead) return;
    this.dead = true;
    if (this.gameMode === "multi" && this.mpWinState === null) {
      this.mpWinState = "lose";
      this.handlers.onSendGameOver?.();
    }
  }

  private fromBag(): PieceType {
    if (!this.bag.length) this.bag = shuffle([...PIECE_TYPES]);
    return this.bag.pop()!;
  }

  private spawn(type: PieceType): Piece {
    const m = cloneMatrix(PIECE_SHAPES[type]);
    return {
      type,
      m,
      c: this.handlers.getPieceColor(type),
      x: ((COLS - m[0].length) / 2) | 0,
      y: type === "I" ? -1 : 0,
    };
  }

  private valid(m: Matrix, ox: number, oy: number): boolean {
    for (let r = 0; r < m.length; r++) {
      for (let c = 0; c < m[r].length; c++) {
        if (!m[r][c]) continue;
        const nx = ox + c,
          ny = oy + r;
        if (nx < 0 || nx >= COLS || ny >= ROWS) return false;
        if (ny >= 0 && this.board[ny][nx]) return false;
      }
    }
    return true;
  }

  private isTSpin(): boolean {
    if (this.cur.type !== "T" || !this.lastWasRotation) return false;
    const corners: Array<[number, number]> = [
      [this.cur.y, this.cur.x],
      [this.cur.y, this.cur.x + 2],
      [this.cur.y + 2, this.cur.x],
      [this.cur.y + 2, this.cur.x + 2],
    ];
    let filled = 0;
    for (const [r, c] of corners) {
      if (r < 0 || r >= ROWS || c < 0 || c >= COLS || this.board[r][c]) filled++;
    }
    return filled >= 3;
  }

  private tryRotate(dir: 1 | -1) {
    const nm = dir > 0 ? rotateCW(this.cur.m) : rotateCCW(this.cur.m);
    for (const k of [0, -1, 1, -2, 2]) {
      if (this.valid(nm, this.cur.x + k, this.cur.y)) {
        this.cur.m = nm;
        this.cur.x += k;
        this.lastWasRotation = true;
        this.lockTimer = 0;
        return;
      }
    }
  }

  private spawnNext() {
    this.cur = this.nxt;
    this.nxt = this.spawn(this.fromBag());
    this.lastWasRotation = false;
    this.lockTimer = 0;
    if (!this.valid(this.cur.m, this.cur.x, this.cur.y)) this.die();
  }

  private showNotif(text: string, color = "#ffdd00") {
    this.notif = { text, color, timer: 1800 };
  }

  private lock() {
    this.pendingTspin = this.isTSpin();
    const { m, x, y, c } = this.cur;

    const risesAboveBoard = m.some((row, r) => row.some((v) => v && y + r < 0));
    if (risesAboveBoard) {
      this.die();
      return;
    }

    for (let r = 0; r < m.length; r++) {
      for (let col = 0; col < m[r].length; col++) {
        if (!m[r][col]) continue;
        this.board[y + r][x + col] = c;
      }
    }
    this.canHold = true;
    this.dropT = 0;
    this.handlers.onSfx?.("/audio/fx/block_down.mp3", 0.6);
    this.handlers.onLockParticles?.(m, x, y, c);
    this.handlers.onRipple?.((x + m[0].length / 2) * BS, (y + m.length / 2) * BS, c);

    const rows: number[] = [];
    for (let r = 0; r < ROWS; r++) if (this.board[r].every((v) => v)) rows.push(r);

    if (rows.length) {
      this.flashRows = rows;
      this.flashPhase = 0;
      this.flashTimer = 0;
    } else {
      if (this.pendingTspin) {
        this.score += 400 * this.level;
        this.showNotif("T-SPIN", "#c840ff");
      }
      this.pendingTspin = false;
      this.spawnNext();
    }
  }

  private finishClear() {
    const rows = this.flashRows!;
    const cleared = rows.length;
    const rowColors: Cell[][] = rows.map((r) => [...this.board[r]]);

    [...rows].sort((a, b) => b - a).forEach((r) => this.board.splice(r, 1));
    for (let i = 0; i < cleared; i++) this.board.unshift(Array(COLS).fill(null));

    let pts: number;
    if (this.pendingTspin) {
      pts = TSPIN_LINE_POINTS[Math.min(cleared, 3)] * this.level;
      this.showNotif(TSPIN_NAMES[Math.min(cleared, 3)], "#c840ff");
    } else {
      pts = NORMAL_LINE_POINTS[Math.min(cleared, 4)] * this.level;
      if (cleared === 4) this.showNotif("TETRIS!", "#00e5ff");
    }
    this.score += pts;
    this.lines += cleared;
    this.level = Math.floor(this.lines / 10) + 1;

    this.handlers.onSfx?.("/audio/fx/line_completed.mp3", 0.7);
    this.handlers.onLineClearParticles?.(rows, rowColors);
    this.boardGlow = 700;
    this.boardGlowColor = this.pendingTspin ? "#c840ff" : cleared === 4 ? "#00e5ff" : "#69f0ae";

    if (this.gameMode === "multi" || this.gameMode === "universal") {
      const gCount = this.pendingTspin ? TSPIN_GARBAGE[Math.min(cleared, 3)] : Math.min(cleared, 4);
      if (gCount > 0) this.handlers.onSendGarbage?.(gCount, (Math.random() * COLS) | 0);
    }

    this.pendingTspin = false;
    this.flashRows = null;
    this.flashPhase = 0;
    this.flashTimer = 0;
    this.spawnNext();
  }

  wireCurrentPiece(): WireCurPiece | null {
    if (!this.cur) return null;
    const { type, x, y, m, c } = this.cur;
    return { type, x, y, m, c };
  }

  // ── Main tick, called once per animation frame while this screen is active ──
  tick(dt: number) {
    if (this.notif) {
      this.notif.timer -= dt;
      if (this.notif.timer <= 0) this.notif = null;
    }
    if (this.boardGlow > 0) this.boardGlow -= dt;

    if (this.paused || this.dead) return;

    if (this.gameMode === "competitive" || this.gameMode === "universal") {
      this.dropI = Math.max(80, 800 - Math.floor(this.score / 5000) * 60);
    }

    if (this.gameMode === "multi" || this.gameMode === "universal") {
      this.mpSyncTimer += dt;
      if (this.mpSyncTimer >= MP_SYNC_MS) {
        this.mpSyncTimer = 0;
        this.handlers.onSyncState?.({
          board: this.board,
          cur: this.wireCurrentPiece(),
          score: this.score,
          lines: this.lines,
          level: this.level,
        });
      }
    }

    if (this.flashRows) {
      this.flashTimer += dt;
      while (this.flashTimer >= FLASH_MS) {
        this.flashTimer -= FLASH_MS;
        if (++this.flashPhase >= FLASH_PHASES) {
          this.finishClear();
          break;
        }
      }
      return;
    }

    const goL = this.keys.has("ArrowLeft") && !this.keys.has("ArrowRight");
    const goR = this.keys.has("ArrowRight") && !this.keys.has("ArrowLeft");
    if (goL) {
      this.dasLeft += dt;
      if (this.dasLeft >= DAS) {
        this.arrLeft += dt;
        if (this.arrLeft >= ARR) {
          if (this.valid(this.cur.m, this.cur.x - 1, this.cur.y)) {
            this.cur.x--;
            this.lockTimer = 0;
          }
          this.arrLeft = 0;
        }
      }
    } else {
      this.dasLeft = 0;
      this.arrLeft = 0;
    }
    if (goR) {
      this.dasRight += dt;
      if (this.dasRight >= DAS) {
        this.arrRight += dt;
        if (this.arrRight >= ARR) {
          if (this.valid(this.cur.m, this.cur.x + 1, this.cur.y)) {
            this.cur.x++;
            this.lockTimer = 0;
          }
          this.arrRight = 0;
        }
      }
    } else {
      this.dasRight = 0;
      this.arrRight = 0;
    }

    if (this.keys.has("ArrowDown")) {
      this.softDropTimer += dt;
      while (this.softDropTimer >= SOFT_DROP_RATE) {
        this.softDropTimer -= SOFT_DROP_RATE;
        if (this.valid(this.cur.m, this.cur.x, this.cur.y + 1)) {
          this.cur.y++;
          this.score++;
          this.dropT = 0;
          this.lockTimer = 0;
        }
      }
    } else {
      this.softDropTimer = 0;
    }

    this.dropT += dt;
    if (this.dropT >= this.dropI) {
      if (this.valid(this.cur.m, this.cur.x, this.cur.y + 1)) {
        this.cur.y++;
        this.lockTimer = 0;
      }
      this.dropT = 0;
    }

    if (!this.valid(this.cur.m, this.cur.x, this.cur.y + 1)) {
      this.lockTimer += dt;
      if (this.lockTimer >= LOCK_DELAY) {
        this.lock();
        this.lockTimer = 0;
      }
    } else {
      this.lockTimer = 0;
    }

    this.randFXTimer += dt;
    if (this.randFXTimer >= this.randFXInterval) {
      this.randFXTimer = 0;
      this.randFXInterval = 2500 + Math.random() * 4500;
      this.handlers.onRandomFX?.();
    }
  }
}
