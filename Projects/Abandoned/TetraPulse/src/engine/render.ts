import { BS, BS_OPP, COLS, NBS, PIECE_SHAPES, ROWS } from "./constants";
import type { TetrisEngine } from "./tetris";
import type { GameMode, PieceType, WireCurPiece, Board } from "./types";
import type { ThemeDef } from "./types";

export interface BoardVisualSettings {
  ghostPiece: boolean;
  gridLines: boolean;
}

export interface OpponentState {
  board: Board | null;
  cur: WireCurPiece | null;
  dead: boolean;
}

export interface BoardShineState {
  x: number;
  active: boolean;
  timer: number;
  interval: number;
}

export function createBoardShineState(): BoardShineState {
  return { x: -200, active: false, timer: 0, interval: 9000 };
}

function bright(hex: string, amt: number): string {
  const r = Math.max(0, Math.min(255, parseInt(hex.slice(1, 3), 16) + amt));
  const g = Math.max(0, Math.min(255, parseInt(hex.slice(3, 5), 16) + amt));
  const b = Math.max(0, Math.min(255, parseInt(hex.slice(5, 7), 16) + amt));
  return `rgb(${r | 0},${g | 0},${b | 0})`;
}

export function drawBlock(ctx: CanvasRenderingContext2D, x: number, y: number, color: string, size: number, alpha = 1) {
  const px = x * size + 1,
    py = y * size + 1,
    w = size - 2,
    h = size - 2;
  ctx.globalAlpha = alpha;
  const main = ctx.createLinearGradient(px, py, px, py + h);
  main.addColorStop(0, bright(color, 38));
  main.addColorStop(0.5, color);
  main.addColorStop(1, bright(color, -28));
  ctx.fillStyle = main;
  ctx.fillRect(px, py, w, h);
  const shine = ctx.createLinearGradient(px, py, px, py + h * 0.46);
  shine.addColorStop(0, "rgba(255,255,255,.6)");
  shine.addColorStop(0.55, "rgba(255,255,255,.18)");
  shine.addColorStop(1, "rgba(255,255,255,0)");
  ctx.fillStyle = shine;
  ctx.fillRect(px, py, w, h * 0.46);
  const bot = ctx.createLinearGradient(px, py + h * 0.8, px, py + h);
  bot.addColorStop(0, "rgba(255,255,255,0)");
  bot.addColorStop(1, "rgba(255,255,255,.07)");
  ctx.fillStyle = bot;
  ctx.fillRect(px, py + h * 0.8, w, h * 0.2);
  ctx.globalAlpha = 1;
}

function drawGhostCell(ctx: CanvasRenderingContext2D, x: number, y: number, ghostRgb: string) {
  const px = x * BS + 1,
    py = y * BS + 1,
    w = BS - 2,
    h = BS - 2;
  ctx.globalAlpha = 0.13;
  ctx.fillStyle = `rgba(${ghostRgb},1)`;
  ctx.fillRect(px, py, w, h);
  ctx.globalAlpha = 0.28;
  ctx.strokeStyle = `rgba(${ghostRgb},1)`;
  ctx.lineWidth = 0.7;
  ctx.strokeRect(px + 0.5, py + 0.5, w - 1, h - 1);
  ctx.globalAlpha = 1;
}

export function drawPreview(
  ctx: CanvasRenderingContext2D,
  canvasEl: HTMLCanvasElement,
  type: PieceType | null,
  color: string | null,
  dimmed: boolean,
) {
  ctx.clearRect(0, 0, canvasEl.width, canvasEl.height);
  if (!type) return;
  const shape = PIECE_SHAPES[type];
  const drawColor = dimmed ? "#1e2a38" : color ?? "#fff";
  const ox = (4 - shape[0].length) >> 1,
    oy = (4 - shape.length) >> 1;
  for (let r = 0; r < shape.length; r++) {
    for (let c = 0; c < shape[r].length; c++) {
      if (shape[r][c]) drawBlock(ctx, ox + c, oy + r, drawColor, NBS, dimmed ? 0.4 : 1);
    }
  }
}

export function drawBoardShine(
  ctx: CanvasRenderingContext2D,
  state: BoardShineState,
  dt: number,
  width: number,
  height: number,
  enabled: boolean,
) {
  if (!enabled) return;
  state.timer += dt;
  if (!state.active && state.timer >= state.interval) {
    state.timer = 0;
    state.interval = 8000 + Math.random() * 7000;
    state.active = true;
    state.x = -120;
  }
  if (state.active) {
    state.x += 3.5;
    if (state.x > width + 120) state.active = false;
    ctx.save();
    const g = ctx.createLinearGradient(state.x - 60, 0, state.x + 60, 0);
    g.addColorStop(0, "rgba(255,255,255,0)");
    g.addColorStop(0.5, "rgba(255,255,255,.05)");
    g.addColorStop(1, "rgba(255,255,255,0)");
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, width, height);
    ctx.restore();
  }
}

function drawBoardGlow(ctx: CanvasRenderingContext2D, glow: number, color: string, width: number, height: number) {
  if (glow <= 0) return;
  const a = Math.min(1, glow / 700) * 0.2;
  ctx.save();
  ctx.globalAlpha = a;
  const g = ctx.createRadialGradient(width / 2, height / 2, 0, width / 2, height / 2, height * 0.75);
  g.addColorStop(0, color);
  g.addColorStop(1, "transparent");
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, width, height);
  ctx.restore();
}

export function renderBoard(
  ctx: CanvasRenderingContext2D,
  boardEl: HTMLCanvasElement,
  engine: TetrisEngine,
  theme: ThemeDef,
  settings: BoardVisualSettings,
) {
  const w = boardEl.width,
    h = boardEl.height;
  const bg = theme.boardBg;
  const bgGrad = ctx.createLinearGradient(0, 0, 0, h);
  bgGrad.addColorStop(0, bg[0]);
  bgGrad.addColorStop(0.5, bg[1]);
  bgGrad.addColorStop(1, bg[2]);
  ctx.fillStyle = bgGrad;
  ctx.fillRect(0, 0, w, h);

  const rim = ctx.createLinearGradient(0, 0, 0, 28);
  rim.addColorStop(0, `rgba(${theme.accentRgb},.08)`);
  rim.addColorStop(1, "rgba(0,0,0,0)");
  ctx.fillStyle = rim;
  ctx.fillRect(0, 0, w, 28);

  if (settings.gridLines) {
    ctx.strokeStyle = `rgba(${theme.accentRgb},.09)`;
    ctx.lineWidth = 0.5;
    for (let r = 0; r <= ROWS; r++) {
      ctx.beginPath();
      ctx.moveTo(0, r * BS);
      ctx.lineTo(COLS * BS, r * BS);
      ctx.stroke();
    }
    for (let c = 0; c <= COLS; c++) {
      ctx.beginPath();
      ctx.moveTo(c * BS, 0);
      ctx.lineTo(c * BS, ROWS * BS);
      ctx.stroke();
    }
  }

  for (let r = 0; r < ROWS; r++) for (let c = 0; c < COLS; c++) if (engine.board[r][c]) drawBlock(ctx, c, r, engine.board[r][c]!, BS);

  if (engine.flashRows && engine.flashPhase % 2 === 0) {
    ctx.save();
    ctx.shadowColor = "#fff";
    ctx.shadowBlur = 26;
    ctx.fillStyle = "rgba(255,255,255,.93)";
    for (const r of engine.flashRows) ctx.fillRect(0, r * BS, COLS * BS, BS);
    ctx.restore();
  }

  if (!engine.dead && !engine.flashRows) {
    if (settings.ghostPiece) {
      const gy = engine.ghostY();
      for (let r = 0; r < engine.cur.m.length; r++) {
        for (let c = 0; c < engine.cur.m[r].length; c++) {
          if (engine.cur.m[r][c]) drawGhostCell(ctx, engine.cur.x + c, gy + r, theme.accentLightRgb);
        }
      }
    }
    ctx.save();
    ctx.shadowColor = engine.cur.c;
    ctx.shadowBlur = 12;
    for (let r = 0; r < engine.cur.m.length; r++) {
      for (let c = 0; c < engine.cur.m[r].length; c++) {
        if (engine.cur.m[r][c] && engine.cur.y + r >= 0) drawBlock(ctx, engine.cur.x + c, engine.cur.y + r, engine.cur.c, BS);
      }
    }
    ctx.restore();
  }

  drawBoardGlow(ctx, engine.boardGlow, engine.boardGlowColor, w, h);

  if (engine.notif && engine.notif.timer > 0) {
    ctx.save();
    ctx.globalAlpha = Math.min(1, engine.notif.timer / 450);
    ctx.textAlign = "center";
    ctx.shadowColor = engine.notif.color;
    ctx.shadowBlur = 30;
    ctx.fillStyle = engine.notif.color;
    ctx.font = "bold 17px Inter, sans-serif";
    ctx.fillText(engine.notif.text, w / 2, h * 0.3);
    ctx.restore();
  }

  if (engine.dead) {
    ctx.fillStyle = "rgba(4,10,22,.86)";
    ctx.fillRect(0, 0, w, h);
    ctx.textAlign = "center";
    if (engine.gameMode === "multi" && engine.mpWinState) {
      ctx.font = "bold 26px Inter, sans-serif";
      ctx.fillStyle = engine.mpWinState === "win" ? "#69f0ae" : "#ff4060";
      ctx.shadowColor = ctx.fillStyle;
      ctx.shadowBlur = 20;
      ctx.fillText(engine.mpWinState === "win" ? "YOU WIN!" : "YOU LOSE", w / 2, h / 2 - 36);
      ctx.shadowBlur = 0;
      ctx.font = "12px Inter, sans-serif";
      ctx.fillStyle = "#3a4a5a";
      ctx.fillText("ESC → Main Menu", w / 2, h / 2 + 16);
    } else {
      ctx.font = "bold 24px Inter, sans-serif";
      ctx.fillStyle = "#fff";
      ctx.fillText("GAME OVER", w / 2, h / 2 - 44);
      ctx.font = "600 13px Inter, sans-serif";
      ctx.fillStyle = "#00e5ff";
      ctx.fillText("Score: " + engine.score.toLocaleString(), w / 2, h / 2 - 12);
      ctx.font = "12px Inter, sans-serif";
      ctx.fillStyle = "#3a4a5a";
      ctx.fillText("Press R to restart", w / 2, h / 2 + 18);
    }
  }
}

export function renderOpponentBoard(
  ctx: CanvasRenderingContext2D,
  canvasEl: HTMLCanvasElement,
  opp: OpponentState,
  deadLabel = "YOU WIN",
  deadColor = "#69f0ae",
) {
  ctx.fillStyle = "#070d1c";
  ctx.fillRect(0, 0, canvasEl.width, canvasEl.height);
  ctx.strokeStyle = "rgba(60,170,255,.06)";
  ctx.lineWidth = 0.5;
  for (let r = 0; r <= ROWS; r++) {
    ctx.beginPath();
    ctx.moveTo(0, r * BS_OPP);
    ctx.lineTo(COLS * BS_OPP, r * BS_OPP);
    ctx.stroke();
  }
  for (let c = 0; c <= COLS; c++) {
    ctx.beginPath();
    ctx.moveTo(c * BS_OPP, 0);
    ctx.lineTo(c * BS_OPP, ROWS * BS_OPP);
    ctx.stroke();
  }
  if (opp.board) {
    for (let r = 0; r < ROWS; r++) {
      for (let c = 0; c < COLS; c++) {
        const cell = opp.board[r][c];
        if (!cell) continue;
        ctx.fillStyle = cell;
        ctx.fillRect(c * BS_OPP + 1, r * BS_OPP + 1, BS_OPP - 2, BS_OPP - 2);
        ctx.fillStyle = "rgba(255,255,255,.2)";
        ctx.fillRect(c * BS_OPP + 2, r * BS_OPP + 2, BS_OPP - 3, 2);
      }
    }
  }
  if (opp.cur && !opp.dead) {
    const { m, x, y, c } = opp.cur;
    ctx.save();
    ctx.shadowColor = c;
    ctx.shadowBlur = 5;
    for (let r = 0; r < m.length; r++) {
      for (let col = 0; col < m[r].length; col++) {
        if (m[r][col] && y + r >= 0) {
          ctx.fillStyle = c;
          ctx.fillRect((x + col) * BS_OPP + 1, (y + r) * BS_OPP + 1, BS_OPP - 2, BS_OPP - 2);
          ctx.fillStyle = "rgba(255,255,255,.25)";
          ctx.fillRect((x + col) * BS_OPP + 2, (y + r) * BS_OPP + 2, BS_OPP - 3, 2);
        }
      }
    }
    ctx.restore();
  }
  if (opp.dead) {
    ctx.fillStyle = "rgba(4,10,22,.82)";
    ctx.fillRect(0, 0, canvasEl.width, canvasEl.height);
    ctx.textAlign = "center";
    ctx.font = "bold 11px Inter, sans-serif";
    ctx.fillStyle = deadColor;
    ctx.shadowColor = deadColor;
    ctx.shadowBlur = 12;
    ctx.fillText(deadLabel, canvasEl.width / 2, canvasEl.height / 2);
  }
}

export type { GameMode };
