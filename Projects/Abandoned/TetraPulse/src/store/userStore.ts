import { create } from "zustand";

const STORAGE_KEY = "tetrapulse-username";

function generateDefaultUsername(): string {
  return "Player" + (1000 + ((Math.random() * 9000) | 0));
}

function loadUsername(): string {
  try {
    const stored = localStorage.getItem(STORAGE_KEY);
    if (stored && stored.trim()) return stored.trim().slice(0, 16);
  } catch {
    /* ignore */
  }
  const generated = generateDefaultUsername();
  try {
    localStorage.setItem(STORAGE_KEY, generated);
  } catch {
    /* ignore */
  }
  return generated;
}

interface UserStore {
  username: string;
  setUsername: (name: string) => void;
}

export const useUserStore = create<UserStore>((set) => ({
  username: loadUsername(),
  setUsername: (raw) => {
    const clean = raw.trim().slice(0, 16);
    set((state) => {
      const next = clean || state.username;
      try {
        localStorage.setItem(STORAGE_KEY, next);
      } catch {
        /* ignore */
      }
      return { username: next };
    });
  },
}));
