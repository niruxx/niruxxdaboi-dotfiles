export class AudioManager {
  private menuMusic = new Audio("/audio/music/main.mp3");
  private gameMusic = new Audio("/audio/music/song.mp3");
  private unlocked = false;
  private musicVolume = 0.7;
  private sfxVolume = 1;

  constructor() {
    this.menuMusic.loop = true;
    this.gameMusic.loop = true;
    this.applyVolumes();
  }

  private applyVolumes() {
    this.menuMusic.volume = 0.45 * this.musicVolume;
    this.gameMusic.volume = 0.55 * this.musicVolume;
  }

  setMusicVolume(v: number) {
    this.musicVolume = v;
    this.applyVolumes();
  }

  setSfxVolume(v: number) {
    this.sfxVolume = v;
  }

  unlock() {
    if (this.unlocked) return;
    this.unlocked = true;
    this.menuMusic.play().catch(() => {});
  }

  playMenu() {
    this.gameMusic.pause();
    if (this.unlocked) this.menuMusic.play().catch(() => {});
  }

  playGame() {
    this.menuMusic.pause();
    if (this.unlocked) this.gameMusic.play().catch(() => {});
  }

  sfx(path: string, vol = 0.65) {
    if (!this.unlocked) return;
    try {
      const s = new Audio(path);
      s.volume = vol * this.sfxVolume;
      s.play().catch(() => {});
    } catch {
      /* audio playback is best-effort */
    }
  }
}

export const audioManager = new AudioManager();
