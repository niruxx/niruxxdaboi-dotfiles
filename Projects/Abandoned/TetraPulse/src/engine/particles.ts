import { BS, COLS } from "./constants";
import type { Cell, Matrix } from "./types";

interface Particle {
  x: number;
  y: number;
  vx: number;
  vy: number;
  size: number;
  alpha: number;
  color: string;
  decay: number;
  type: "star" | "shard";
}

interface Ripple {
  x: number;
  y: number;
  r: number;
  maxR: number;
  alpha: number;
  color: string;
}

const RANDOM_FX_COLORS = ["#fff", "#00e5ff", "#c840ff", "#69f0ae", "#ffea00"];

export class ParticleSystem {
  enabled = true;
  private particles: Particle[] = [];
  private ripples: Ripple[] = [];

  clear() {
    this.particles = [];
    this.ripples = [];
  }

  addLockParticles(m: Matrix, px: number, py: number, color: string) {
    if (!this.enabled || this.particles.length > 120) return;
    for (let r = 0; r < m.length; r++) {
      for (let c = 0; c < m[r].length; c++) {
        if (!m[r][c]) continue;
        const bx = (px + c + 0.5) * BS,
          by = (py + r + 0.5) * BS;
        for (let i = 0; i < 5; i++) {
          const a = Math.random() * Math.PI * 2,
            s = 1.2 + Math.random() * 2.8;
          this.particles.push({
            x: bx,
            y: by,
            vx: Math.cos(a) * s,
            vy: Math.sin(a) * s - 0.8,
            size: 1.8 + Math.random() * 2.5,
            alpha: 0.95,
            color,
            decay: 0.018 + Math.random() * 0.018,
            type: "star",
          });
        }
      }
    }
  }

  addLineClearParticles(rows: number[], rowColors: Cell[][]) {
    if (!this.enabled) return;
    rows.forEach((r, i) => {
      for (let c = 0; c < COLS; c++) {
        const bx = (c + 0.5) * BS,
          by = (r + 0.5) * BS,
          col = rowColors[i][c] || "#fff",
          dir = c < COLS / 2 ? -1 : 1;
        for (let i2 = 0; i2 < 3; i2++) {
          this.particles.push({
            x: bx,
            y: by,
            vx: dir * (2.5 + Math.random() * 5),
            vy: (Math.random() - 0.5) * 2.5,
            size: 3 + Math.random() * 4,
            alpha: 1,
            color: col,
            decay: 0.012 + Math.random() * 0.012,
            type: "shard",
          });
        }
      }
    });
  }

  addRipple(x: number, y: number, color: string) {
    if (!this.enabled) return;
    this.ripples.push({ x, y, r: 2, maxR: 55, alpha: 0.7, color });
  }

  addRandomBoardFX(boardWidthPx: number, boardHeightPx: number) {
    if (!this.enabled) return;
    const rx = Math.random() * boardWidthPx,
      ry = Math.random() * boardHeightPx;
    const color = RANDOM_FX_COLORS[(Math.random() * RANDOM_FX_COLORS.length) | 0];
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2,
        s = 0.8 + Math.random() * 1.8;
      this.particles.push({
        x: rx,
        y: ry,
        vx: Math.cos(a) * s,
        vy: Math.sin(a) * s,
        size: 1.5 + Math.random() * 2,
        alpha: 0.7,
        color,
        decay: 0.01 + Math.random() * 0.01,
        type: "star",
      });
    }
    if (Math.random() < 0.5) this.addRipple(rx, ry, color);
  }

  draw(ctx: CanvasRenderingContext2D) {
    for (let i = this.particles.length - 1; i >= 0; i--) {
      const p = this.particles[i];
      p.x += p.vx;
      p.y += p.vy;
      if (p.type === "star") p.vy += 0.06;
      p.alpha -= p.decay;
      if (p.alpha <= 0) {
        this.particles.splice(i, 1);
        continue;
      }
      ctx.save();
      ctx.globalAlpha = p.alpha;
      ctx.shadowColor = p.color;
      ctx.shadowBlur = 10;
      ctx.fillStyle = p.color;
      if (p.type === "star") {
        const s = p.size;
        ctx.beginPath();
        ctx.moveTo(p.x, p.y - s);
        ctx.lineTo(p.x + s * 0.22, p.y - s * 0.22);
        ctx.lineTo(p.x + s, p.y);
        ctx.lineTo(p.x + s * 0.22, p.y + s * 0.22);
        ctx.lineTo(p.x, p.y + s);
        ctx.lineTo(p.x - s * 0.22, p.y + s * 0.22);
        ctx.lineTo(p.x - s, p.y);
        ctx.lineTo(p.x - s * 0.22, p.y - s * 0.22);
        ctx.closePath();
        ctx.fill();
      } else {
        ctx.fillRect(p.x - p.size / 2, p.y - p.size / 2, p.size, p.size);
      }
      ctx.restore();
    }

    for (let i = this.ripples.length - 1; i >= 0; i--) {
      const r = this.ripples[i];
      r.r += 2.5;
      r.alpha = 0.7 * (1 - r.r / r.maxR);
      if (r.alpha <= 0) {
        this.ripples.splice(i, 1);
        continue;
      }
      ctx.save();
      ctx.globalAlpha = r.alpha;
      ctx.strokeStyle = r.color;
      ctx.lineWidth = 1.5;
      ctx.shadowColor = r.color;
      ctx.shadowBlur = 12;
      ctx.beginPath();
      ctx.arc(r.x, r.y, r.r, 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
    }
  }
}
