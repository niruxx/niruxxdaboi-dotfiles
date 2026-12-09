package game;

import java.awt.event.KeyEvent;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.util.Properties;

/** Persisted local user preferences (config.properties in the project
 *  root): audio, video, gameplay and control settings. The multiplayer relay
 *  server address lives separately in config.conf - see net.NetworkSettings. */
public class GameConfig {
    private static final File FILE = new File("config.properties");

    public enum Difficulty { EASY, NORMAL, HARD }

    public boolean musicEnabled = true;
    public boolean sfxEnabled = true;
    public boolean fullscreen = false;
    public boolean screenShake = true;
    public boolean damageFlash = true;
    public Difficulty difficulty = Difficulty.NORMAL;
    public int attackKey = KeyEvent.VK_J;
    public int bombKey = KeyEvent.VK_K;
    public int arrowKey = KeyEvent.VK_L;
    public int grabKey = KeyEvent.VK_I;
    public int pauseKey = KeyEvent.VK_P;

    public static GameConfig load() {
        GameConfig cfg = new GameConfig();
        if (!FILE.exists()) return cfg;
        Properties p = new Properties();
        try (FileInputStream in = new FileInputStream(FILE)) {
            p.load(in);
            cfg.musicEnabled = Boolean.parseBoolean(p.getProperty("musicEnabled", "true"));
            cfg.sfxEnabled = Boolean.parseBoolean(p.getProperty("sfxEnabled", "true"));
            cfg.fullscreen = Boolean.parseBoolean(p.getProperty("fullscreen", "false"));
            cfg.screenShake = Boolean.parseBoolean(p.getProperty("screenShake", "true"));
            cfg.damageFlash = Boolean.parseBoolean(p.getProperty("damageFlash", "true"));
            try {
                cfg.difficulty = Difficulty.valueOf(p.getProperty("difficulty", "NORMAL"));
            } catch (IllegalArgumentException ignored) {
                cfg.difficulty = Difficulty.NORMAL;
            }
            cfg.attackKey = Integer.parseInt(p.getProperty("attackKey", String.valueOf(KeyEvent.VK_J)));
            cfg.bombKey = Integer.parseInt(p.getProperty("bombKey", String.valueOf(KeyEvent.VK_K)));
            cfg.arrowKey = Integer.parseInt(p.getProperty("arrowKey", String.valueOf(KeyEvent.VK_L)));
            cfg.grabKey = Integer.parseInt(p.getProperty("grabKey", String.valueOf(KeyEvent.VK_I)));
            cfg.pauseKey = Integer.parseInt(p.getProperty("pauseKey", String.valueOf(KeyEvent.VK_P)));
        } catch (IOException | NumberFormatException ignored) {
        }
        return cfg;
    }

    public void resetControls() {
        attackKey = KeyEvent.VK_J;
        bombKey = KeyEvent.VK_K;
        arrowKey = KeyEvent.VK_L;
        grabKey = KeyEvent.VK_I;
        pauseKey = KeyEvent.VK_P;
    }

    public void save() {
        Properties p = new Properties();
        p.setProperty("musicEnabled", Boolean.toString(musicEnabled));
        p.setProperty("sfxEnabled", Boolean.toString(sfxEnabled));
        p.setProperty("fullscreen", Boolean.toString(fullscreen));
        p.setProperty("screenShake", Boolean.toString(screenShake));
        p.setProperty("damageFlash", Boolean.toString(damageFlash));
        p.setProperty("difficulty", difficulty.name());
        p.setProperty("attackKey", String.valueOf(attackKey));
        p.setProperty("bombKey", String.valueOf(bombKey));
        p.setProperty("arrowKey", String.valueOf(arrowKey));
        p.setProperty("grabKey", String.valueOf(grabKey));
        p.setProperty("pauseKey", String.valueOf(pauseKey));
        try (FileOutputStream out = new FileOutputStream(FILE)) {
            p.store(out, "Triforce Royale settings");
        } catch (IOException ignored) {
        }
    }
}
