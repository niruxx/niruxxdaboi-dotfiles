import { motion } from "motion/react";
import { useMemo } from "react";
import { useSettingsStore } from "../stores/settings";

function Snowfall() {
  const flakes = useMemo(
    () =>
      Array.from({ length: 60 }, () => ({
        left: Math.random() * 100,
        size: 2 + Math.random() * 4,
        duration: 8 + Math.random() * 12,
        delay: -Math.random() * 20,
        drift: (Math.random() - 0.5) * 60,
        opacity: 0.25 + Math.random() * 0.5,
      })),
    [],
  );

  return (
    <div className="absolute inset-0 overflow-hidden">
      {flakes.map((f, i) => (
        <motion.span
          key={i}
          className="absolute top-[-5%] rounded-full bg-white"
          style={{ left: `${f.left}%`, width: f.size, height: f.size, opacity: f.opacity }}
          animate={{ y: ["0vh", "110vh"], x: [0, f.drift] }}
          transition={{ duration: f.duration, delay: f.delay, repeat: Infinity, ease: "linear" }}
        />
      ))}
    </div>
  );
}

/** Width in SVG units of a single repeating wave tile, rendered as a CSS
 * `repeat-x` background image so it tiles seamlessly across any window width
 * (a fixed number of DOM-rendered copies previously left the screen visibly
 * cut off past their combined width). Must match the `-560px` endpoint of
 * the `xmb-scroll` keyframes in index.css. */
const TILE_WIDTH = 560;

interface RibbonSpec {
  id: string;
  top: number; // % from top of the screen
  height: number; // svg viewBox height, in px
  amplitude: number;
  thickness: number;
  periods: number; // must be an integer for seamless tiling
  hueFrom: number;
  hueTo: number;
  opacity: number;
  duration: number; // seconds for one full left-to-right loop
  bobDuration: number;
}

// Broad, unhurried undulations (real XMB waves drift very slowly) layered
// bottom-to-top: lower ribbons are thicker, brighter, and closer, thinning
// and dimming toward the top of the screen for a sense of depth.
const RIBBONS: RibbonSpec[] = [
  { id: "r1", top: 90, height: 80, amplitude: 12, thickness: 30, periods: 1, hueFrom: 198, hueTo: 188, opacity: 0.55, duration: 34, bobDuration: 9 },
  { id: "r2", top: 76, height: 100, amplitude: 18, thickness: 38, periods: 1, hueFrom: 208, hueTo: 196, opacity: 0.48, duration: 44, bobDuration: 11 },
  { id: "r3", top: 60, height: 120, amplitude: 24, thickness: 46, periods: 1, hueFrom: 214, hueTo: 200, opacity: 0.4, duration: 54, bobDuration: 13 },
  { id: "r4", top: 44, height: 130, amplitude: 26, thickness: 48, periods: 1, hueFrom: 220, hueTo: 204, opacity: 0.3, duration: 64, bobDuration: 16 },
  { id: "r5", top: 28, height: 110, amplitude: 20, thickness: 38, periods: 1, hueFrom: 226, hueTo: 208, opacity: 0.2, duration: 74, bobDuration: 19 },
];

/** Builds a closed polygon path for a wavy ribbon: a sine-curved top edge and
 * a parallel bottom edge offset by `thickness`, forming a flowing band. */
function buildRibbonPath(width: number, baseline: number, amplitude: number, thickness: number, periods: number): string {
  const steps = 48;
  const top: string[] = [];
  const bottom: string[] = [];
  for (let i = 0; i <= steps; i++) {
    const t = i / steps;
    const x = t * width;
    const y = baseline + Math.sin(t * Math.PI * 2 * periods) * amplitude;
    top.push(`${x.toFixed(1)},${y.toFixed(1)}`);
  }
  for (let i = steps; i >= 0; i--) {
    const t = i / steps;
    const x = t * width;
    const y = baseline + thickness + Math.sin(t * Math.PI * 2 * periods) * amplitude;
    bottom.push(`${x.toFixed(1)},${y.toFixed(1)}`);
  }
  return `M${top.join(" L")} L${bottom.join(" L")} Z`;
}

/** Just the top edge of the ribbon, traced as an open path for a glossy
 * specular highlight stroke. */
function buildTopEdgePath(width: number, baseline: number, amplitude: number, periods: number): string {
  const steps = 48;
  const pts: string[] = [];
  for (let i = 0; i <= steps; i++) {
    const t = i / steps;
    const x = t * width;
    const y = baseline + Math.sin(t * Math.PI * 2 * periods) * amplitude;
    pts.push(`${x.toFixed(1)},${y.toFixed(1)}`);
  }
  return `M${pts.join(" L")}`;
}

/** Renders one ribbon tile as a standalone, self-contained SVG document (own
 * gradient defs, no shared ids) and encodes it as a data URI so it can be
 * used as a CSS `background-image` — tiled with `repeat-x` so it always
 * fills the full window width, however wide, from the very first frame. */
function buildRibbonTileDataUri(spec: RibbonSpec, baseline: number): string {
  const fillPath = buildRibbonPath(TILE_WIDTH, baseline, spec.amplitude, spec.thickness, spec.periods);
  const topEdge = buildTopEdgePath(TILE_WIDTH, baseline, spec.amplitude, spec.periods);
  const highlightOpacity = Math.min(spec.opacity * 0.9, 0.75);
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${TILE_WIDTH}" height="${spec.height}" viewBox="0 0 ${TILE_WIDTH} ${spec.height}">
    <defs>
      <linearGradient id="grad" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0%" stop-color="hsla(${spec.hueFrom}, 85%, 60%, 0)" />
        <stop offset="40%" stop-color="hsla(${spec.hueFrom}, 85%, 62%, ${spec.opacity})" />
        <stop offset="55%" stop-color="hsla(${spec.hueTo}, 90%, 80%, ${Math.min(spec.opacity * 1.3, 0.85)})" />
        <stop offset="100%" stop-color="hsla(${spec.hueTo}, 85%, 55%, 0)" />
      </linearGradient>
      <linearGradient id="hl" x1="0" y1="0" x2="1" y2="0">
        <stop offset="0%" stop-color="rgba(255, 255, 255, 0)" />
        <stop offset="45%" stop-color="rgba(255, 255, 255, ${highlightOpacity})" />
        <stop offset="60%" stop-color="rgba(255, 255, 255, ${highlightOpacity})" />
        <stop offset="100%" stop-color="rgba(255, 255, 255, 0)" />
      </linearGradient>
    </defs>
    <path d="${fillPath}" fill="url(#grad)" />
    <path d="${topEdge}" fill="none" stroke="url(#hl)" stroke-width="2.5" stroke-linecap="round" />
  </svg>`;
  return `data:image/svg+xml,${encodeURIComponent(svg)}`;
}

function Ribbon({ spec }: { spec: RibbonSpec }) {
  const baseline = spec.height / 2 - spec.thickness / 2;
  const dataUri = useMemo(() => buildRibbonTileDataUri(spec, baseline), [spec, baseline]);

  return (
    <motion.div
      className="absolute inset-x-0"
      style={{ top: `${spec.top}%`, height: spec.height }}
      animate={{ y: [0, -6, 0] }}
      transition={{ duration: spec.bobDuration, repeat: Infinity, ease: "easeInOut" }}
    >
      <div
        className="xmb-ribbon-scroll h-full w-full"
        style={{
          backgroundImage: `url("${dataUri}")`,
          backgroundRepeat: "repeat-x",
          backgroundSize: `${TILE_WIDTH}px ${spec.height}px`,
          animationDuration: `${spec.duration}s`,
        }}
      />
    </motion.div>
  );
}

/** Flowing, glossy horizontal ribbons that drift left to right, evoking the
 * PS3 XMB dashboard's "wave" backdrop. */
function XmbWaves() {
  return (
    <div
      className="absolute inset-0 overflow-hidden"
      style={{
        background:
          "radial-gradient(ellipse 70% 55% at 50% 8%, #0c2038 0%, transparent 60%), " +
          "radial-gradient(ellipse 100% 75% at 50% 105%, #0e2c4d 0%, #061323 50%, #02060a 100%)",
      }}
    >
      {/* Soft ambient light source, like the XMB's own subtle glow — pulses
          gently rather than moving, sitting behind the ribbons. */}
      <motion.div
        className="absolute left-1/2 top-[55%] h-[60%] w-[70%] -translate-x-1/2 -translate-y-1/2 rounded-full blur-3xl"
        style={{ background: "radial-gradient(ellipse, rgb(140 190 255 / 0.16), transparent 70%)" }}
        animate={{ opacity: [0.7, 1, 0.7] }}
        transition={{ duration: 12, repeat: Infinity, ease: "easeInOut" }}
      />
      {RIBBONS.map((spec) => (
        <Ribbon key={spec.id} spec={spec} />
      ))}
    </div>
  );
}

function MinimalBreathing() {
  return (
    <motion.div
      className="absolute inset-0"
      style={{
        background:
          "radial-gradient(ellipse 80% 60% at 50% 0%, color-mix(in srgb, var(--color-accent-blue) 10%, transparent), transparent)",
      }}
      animate={{ opacity: [0.5, 1, 0.5] }}
      transition={{ duration: 10, repeat: Infinity, ease: "easeInOut" }}
    />
  );
}

export function BackgroundLayer() {
  const mode = useSettingsStore((s) => s.settings.background_animation);

  if (mode === "none") return null;

  return (
    <div className="pointer-events-none fixed inset-0 z-0" aria-hidden>
      {mode === "snowfall" && <Snowfall />}
      {mode === "xmb" && <XmbWaves />}
      {mode === "minimal" && <MinimalBreathing />}
    </div>
  );
}
