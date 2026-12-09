package game;

import javazoom.jl.decoder.JavaLayerException;
import javazoom.jl.player.Player;

import java.io.BufferedInputStream;
import java.io.File;
import java.io.FileInputStream;
import java.util.Map;

/** Plays the .mp3 assets in src/sounds via JLayer. Music loops on a dedicated
 *  thread until replaced or stopped; sound effects are fire-and-forget. */
public class SoundManager {
    private static final String DIR = "src/sounds/";

    // Some source clips run far longer than the moment they're used for
    // (e.g. credits.mp3 is a multi-minute track just for a short win screen);
    // cap playback so they don't drone on. Music tracks past their cap loop
    // back to their own start rather than playing out in full each time.
    private static final Map<String, Double> MAX_DURATION_SEC = Map.of(
            "fanfare.mp3", 3.5,
            "credits.mp3", 18.0
    );

    /** Schedules p to be force-closed after name's cap, if it has one. stillActive
     *  is checked (not just re-read) at fire time so a stale cap from an earlier
     *  loop iteration or a since-replaced track can't close the wrong player. */
    private void capPlayback(String name, Player p, java.util.function.BooleanSupplier stillActive) {
        Double cap = MAX_DURATION_SEC.get(name);
        if (cap == null) return;
        Thread capThread = new Thread(() -> {
            try {
                Thread.sleep((long) (cap * 1000));
            } catch (InterruptedException ignored) {
                return;
            }
            if (stillActive.getAsBoolean()) {
                try { p.close(); } catch (Exception ignored2) { }
            }
        });
        capThread.setDaemon(true);
        capThread.start();
    }

    private Thread musicThread;
    private volatile Player musicPlayer;
    private volatile String currentMusic;
    private volatile boolean musicEnabled = true;
    private volatile boolean sfxEnabled = true;

    public void setMusicEnabled(boolean enabled) {
        musicEnabled = enabled;
        if (!enabled) stopMusic();
    }

    public void setSfxEnabled(boolean enabled) {
        sfxEnabled = enabled;
    }

    public boolean isMusicEnabled() { return musicEnabled; }
    public boolean isSfxEnabled() { return sfxEnabled; }

    public synchronized void playMusic(String name) {
        if (!musicEnabled) { currentMusic = name; return; }
        if (name.equals(currentMusic) && musicThread != null && musicThread.isAlive()) return;
        stopMusic();
        currentMusic = name;
        musicThread = new Thread(() -> loopMusic(name));
        musicThread.setDaemon(true);
        musicThread.start();
    }

    private void loopMusic(String name) {
        while (name.equals(currentMusic)) {
            try (FileInputStream fis = new FileInputStream(new File(DIR + name))) {
                Player p = new Player(new BufferedInputStream(fis));
                musicPlayer = p;
                capPlayback(name, p, () -> musicPlayer == p);
                p.play();
            } catch (JavaLayerException | java.io.IOException e) {
                return;
            }
        }
    }

    public synchronized void stopMusic() {
        currentMusic = null;
        if (musicPlayer != null) {
            musicPlayer.close();
            musicPlayer = null;
        }
    }

    public void playSfx(String name) {
        if (!sfxEnabled) return;
        Thread t = new Thread(() -> {
            try (FileInputStream fis = new FileInputStream(new File(DIR + name))) {
                Player p = new Player(new BufferedInputStream(fis));
                boolean[] done = {false};
                capPlayback(name, p, () -> !done[0]);
                p.play();
                done[0] = true;
            } catch (JavaLayerException | java.io.IOException ignored) {
            }
        });
        t.setDaemon(true);
        t.start();
    }
}
