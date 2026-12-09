import type { ThemeDef, ThemeId } from "./types";

export const THEMES: Record<ThemeId, ThemeDef> = {
  aero: {
    id: "aero",
    name: "Frutiger Aero",
    icon: "💧",
    desc: "Glassy blue & bubbles",
    accentRgb: "0,229,255",
    accentLightRgb: "140,215,255",
    sceneGradient: `radial-gradient(ellipse 70% 55% at 18% 30%, rgba(0,110,220,0.3) 0%, transparent 65%),
      radial-gradient(ellipse 55% 65% at 82% 68%, rgba(0,175,160,0.2) 0%, transparent 65%),
      radial-gradient(ellipse 80% 80% at 50% 50%, rgba(8,40,90,0.5) 0%, transparent 80%),
      linear-gradient(160deg, #030b18 0%, #06122a 40%, #091c38 70%, #03080f 100%)`,
    boardBg: ["#091626", "#0c1e32", "#071222"],
    swatch: "linear-gradient(135deg,#0a2540,#00b8d9 60%,#7fe8ff)",
    rainColors: ["#00e5ff", "#ff4081", "#ffea00", "#69f0ae", "#ff6d00", "#651fff", "#f50057"],
    pieces: { I: "#00e5ff", O: "#ffea00", T: "#c840ff", S: "#69f0ae", Z: "#f50057", J: "#2979ff", L: "#ff6d00" },
  },
  retro: {
    id: "retro",
    name: "Retro Classic",
    icon: "🕹️",
    desc: "CRT green phosphor arcade",
    accentRgb: "51,255,102",
    accentLightRgb: "150,255,170",
    sceneGradient: `radial-gradient(ellipse 90% 70% at 50% 30%, rgba(20,60,20,0.35) 0%, transparent 70%),
      linear-gradient(160deg, #020402 0%, #06110a 45%, #030b05 75%, #010301 100%)`,
    boardBg: ["#020402", "#06130a", "#010401"],
    swatch: "linear-gradient(135deg,#020402,#0d3d1a 55%,#33ff66)",
    rainColors: ["#33ff66", "#1fcf4a", "#8dffb0", "#0f8f30", "#66ff99", "#22aa44"],
    pieces: { I: "#33ff66", O: "#e8ff33", T: "#33e0ff", S: "#8dffb0", Z: "#ff5533", J: "#3377ff", L: "#ffaa22" },
  },
  synthwave: {
    id: "synthwave",
    name: "Synthwave",
    icon: "🌆",
    desc: "Neon grid sunset",
    accentRgb: "255,46,196",
    accentLightRgb: "200,140,255",
    sceneGradient: `radial-gradient(ellipse 70% 50% at 50% 20%, rgba(255,110,190,0.28) 0%, transparent 65%),
      radial-gradient(ellipse 80% 60% at 50% 100%, rgba(120,40,200,0.35) 0%, transparent 70%),
      linear-gradient(160deg, #1a0630 0%, #2c0a45 35%, #3d0f3a 65%, #10041c 100%)`,
    boardBg: ["#1a0630", "#2a0f45", "#120420"],
    swatch: "linear-gradient(135deg,#1a0630,#8b2fff 55%,#ff2ec4)",
    rainColors: ["#ff2ec4", "#8b2fff", "#00e5ff", "#ff6ec7", "#ffea00", "#7b2ff7"],
    pieces: { I: "#00e5ff", O: "#ffea00", T: "#8b2fff", S: "#00ffa2", Z: "#ff2ec4", J: "#3f6bff", L: "#ff8a2e" },
  },
  minimal: {
    id: "minimal",
    name: "Minimal Dark",
    icon: "◻",
    desc: "Flat & distraction-free",
    accentRgb: "180,190,200",
    accentLightRgb: "210,215,220",
    sceneGradient: `linear-gradient(160deg, #101114 0%, #17181c 50%, #0d0e10 100%)`,
    boardBg: ["#141518", "#1a1b1f", "#101113"],
    swatch: "linear-gradient(135deg,#0d0e10,#3a3d44 55%,#b4bec8)",
    rainColors: ["#b4bec8", "#8a929c", "#e4e8ec", "#6e747c"],
    pieces: { I: "#8fd7ff", O: "#ffe28a", T: "#c9a8ff", S: "#9be8b8", Z: "#ff9a9a", J: "#9ab6ff", L: "#ffc08a" },
  },
};

export const THEME_IDS: ThemeId[] = ["aero", "retro", "synthwave", "minimal"];

export function applyThemeToDocument(id: ThemeId) {
  const t = THEMES[id] ?? THEMES.aero;
  const root = document.documentElement;
  root.style.setProperty("--accent-rgb", t.accentRgb);
  root.style.setProperty("--accent-light-rgb", t.accentLightRgb);
  root.style.setProperty("--ghost-rgb", t.accentLightRgb);
  root.style.setProperty("--scene-gradient", t.sceneGradient);
  root.setAttribute("data-theme", id);
}
