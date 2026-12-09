import { create } from "zustand";
import type { Settings, ThemeId } from "../engine/types";

const STORAGE_KEY = "tetrapulse-settings";

const DEFAULT_SETTINGS: Settings = {
  theme: "aero",
  musicVolume: 0.7,
  sfxVolume: 1,
  ghostPiece: true,
  gridLines: true,
  particles: true,
  bgEffects: true,
};

function loadSettings(): Settings {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) return { ...DEFAULT_SETTINGS, ...JSON.parse(raw) };
  } catch {
    /* ignore malformed storage */
  }
  return { ...DEFAULT_SETTINGS };
}

function persistSettings(s: Settings) {
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(s));
  } catch {
    /* ignore quota errors */
  }
}

interface SettingsStore extends Settings {
  setTheme: (theme: ThemeId) => void;
  setMusicVolume: (v: number) => void;
  setSfxVolume: (v: number) => void;
  setGhostPiece: (v: boolean) => void;
  setGridLines: (v: boolean) => void;
  setParticles: (v: boolean) => void;
  setBgEffects: (v: boolean) => void;
}

export const useSettingsStore = create<SettingsStore>((set, get) => {
  const update = (patch: Partial<Settings>) => {
    set(patch);
    persistSettings(get());
  };
  return {
    ...loadSettings(),
    setTheme: (theme) => update({ theme }),
    setMusicVolume: (musicVolume) => update({ musicVolume }),
    setSfxVolume: (sfxVolume) => update({ sfxVolume }),
    setGhostPiece: (ghostPiece) => update({ ghostPiece }),
    setGridLines: (gridLines) => update({ gridLines }),
    setParticles: (particles) => update({ particles }),
    setBgEffects: (bgEffects) => update({ bgEffects }),
  };
});
