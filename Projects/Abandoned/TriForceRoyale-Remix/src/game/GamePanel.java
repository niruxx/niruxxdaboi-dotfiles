package game;

import entity.Bomb;
import entity.Bush;
import entity.Chest;
import entity.Enemy;
import entity.Pickup;
import entity.Player;
import entity.Projectile;
import entity.Weapon;
import net.NetworkClient;
import net.NetworkSettings;
import world.Direction;
import world.Door;
import world.Exit;
import world.Room;
import world.World;

import javax.swing.JFrame;
import java.awt.Canvas;
import java.awt.Color;
import java.awt.Font;
import java.awt.GradientPaint;
import java.awt.Graphics2D;
import java.awt.Rectangle;
import java.awt.RenderingHints;
import java.awt.image.BufferStrategy;
import java.awt.image.BufferedImage;
import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;

public class GamePanel extends Canvas implements Runnable {
    private static final int PANEL_WIDTH = Config.GAME_WIDTH;
    // The HUD is an overlay drawn on top of the room, not a reserved strip
    // above it, so the canvas is exactly the room's own size - no black bar
    // eating into the play area.
    private static final int PANEL_HEIGHT = Config.GAME_HEIGHT;
    private static final String[] SLASH_SFX = {"swordSlash1.mp3", "swordSlash2.mp3", "swordSlash3.mp3", "swordSlash4.mp3"};

    private final KeyHandler keyHandler = new KeyHandler();
    private final SoundManager sound = new SoundManager();
    private final GameConfig config = GameConfig.load();
    private final NetworkSettings networkSettings = NetworkSettings.load();
    private final NetworkClient net = new NetworkClient();
    private JFrame ownerFrame;
    private Thread gameThread;

    private GameState state = GameState.TITLE;

    // ---- title menu ----
    private int titleIndex = 0;
    private static final String[] TITLE_OPTIONS = {"START", "MULTIPLAYER", "SETTINGS", "CONTROLS"};

    // ---- settings menu ----
    private int settingsTab = 0;
    private int settingsIndex = 0;
    private String rebindAction = null;
    private static final String[] SETTINGS_TABS = {"AUDIO", "VIDEO", "GAMEPLAY", "CONTROLS"};
    private static final String[] AUDIO_LABELS = {"Music", "Sound FX"};
    private static final String[] VIDEO_LABELS = {"Fullscreen", "Screen Shake", "Damage Flash"};
    private static final String[] GAMEPLAY_LABELS = {"Difficulty"};
    private static final String[] CONTROLS_LABELS = {"Attack Key", "Bomb Key", "Arrow Key", "Grab Key", "Pause Key", "Reset to Defaults"};

    // ---- multiplayer menu / lobby ----
    private int mpIndex = 0;
    private static final String[] MP_OPTIONS = {"HOST GAME", "JOIN GAME", "BACK"};
    private boolean enteringJoinCode = false;
    private final StringBuilder joinCodeInput = new StringBuilder();

    // ---- multiplayer session ----
    private boolean multiplayer = false;
    private boolean isHost = false;
    private final RemotePeer remote = new RemotePeer();
    private double netBroadcastTimer = 0;
    private double netSendTimer = 0;
    private double remoteHurtCooldown = 0;

    private World world;
    private Room currentRoom;
    private Player player;
    private final List<Projectile> projectiles = new ArrayList<>();
    private final List<Bomb> bombs = new ArrayList<>();

    private String popupText;
    private double popupTimer;
    private double winTimer;
    private boolean bossFanfarePlayed;
    private Bush carriedBush;
    private static final double GRAB_REACH = 26;
    private static final double THROW_SPEED = 620;
    private int invIndex = 0; // selected slot on the inventory screen

    // ---- screen shake (Video > Screen Shake) ----
    private double shakeTimer = 0;
    private double shakeMagnitude = 0;

    private void triggerShake(double magnitude, double duration) {
        if (!config.screenShake) return;
        shakeMagnitude = magnitude;
        shakeTimer = duration;
    }

    public GamePanel() {
        setBackground(Color.BLACK);
        setFocusable(true);
        setIgnoreRepaint(true);
        // Tab opens the inventory - without this AWT swallows it for focus traversal
        setFocusTraversalKeysEnabled(false);
        addKeyListener(keyHandler);
        sound.setMusicEnabled(config.musicEnabled);
        sound.setSfxEnabled(config.sfxEnabled);
        applyKeyBindings();
        applyDifficulty();
        Player.flashOnHit = config.damageFlash;
    }

    public void setOwnerFrame(JFrame frame) {
        this.ownerFrame = frame;
    }

    public void startGameThread() {
        gameThread = new Thread(this);
        gameThread.start();
    }

    @Override
    public void run() {
        double nsPerUpdate = 1_000_000_000.0 / 60.0;
        long lastTime = System.nanoTime();
        double delta = 0;
        while (true) {
            long now = System.nanoTime();
            delta += (now - lastTime) / nsPerUpdate;
            lastTime = now;
            int updates = 0;
            while (delta >= 1 && updates < 5) {
                update(1.0 / 60.0);
                delta--;
                updates++;
            }
            render();
            Thread.yield();
        }
    }

    // ---------------------------------------------------------------- update

    private void update(double dt) {
        switch (state) {
            case TITLE: updateTitle(); break;
            case CONTROLS: updateControls(); break;
            case SETTINGS: updateSettings(); break;
            case MULTIPLAYER_MENU: updateMultiplayerMenu(); break;
            case MULTIPLAYER_HOST: updateMultiplayerHost(); break;
            case MULTIPLAYER_JOIN: updateMultiplayerJoin(); break;
            case PLAYING: updatePlaying(dt); break;
            case PAUSED: updatePaused(); break;
            case INVENTORY: updateInventory(); break;
            case GAME_OVER: updateGameOver(); break;
            case WIN: updateWin(dt); break;
        }
    }

    private void updateTitle() {
        sound.playMusic("main-menu.mp3");
        if (keyHandler.menuUpPressed()) titleIndex = (titleIndex + TITLE_OPTIONS.length - 1) % TITLE_OPTIONS.length;
        if (keyHandler.menuDownPressed()) titleIndex = (titleIndex + 1) % TITLE_OPTIONS.length;
        if (keyHandler.enterPressed()) {
            switch (titleIndex) {
                case 0: startGame(); break;
                case 1: mpIndex = 0; state = GameState.MULTIPLAYER_MENU; break;
                case 2: settingsTab = 0; settingsIndex = 0; rebindAction = null; state = GameState.SETTINGS; break;
                default: state = GameState.CONTROLS; break;
            }
        }
    }

    private void updateControls() {
        if (keyHandler.enterPressed() || keyHandler.escPressed()) state = GameState.TITLE;
    }

    private String[] currentSettingsLabels() {
        switch (settingsTab) {
            case 0: return AUDIO_LABELS;
            case 1: return VIDEO_LABELS;
            case 2: return GAMEPLAY_LABELS;
            default: return CONTROLS_LABELS;
        }
    }

    private void updateSettings() {
        if (rebindAction != null) {
            if (keyHandler.escPressed()) { rebindAction = null; return; }
            int code = keyHandler.consumeLastKeyCode();
            if (code != -1 && code != java.awt.event.KeyEvent.VK_ESCAPE) {
                switch (rebindAction) {
                    case "attack": config.attackKey = code; keyHandler.setAttackKey(code); break;
                    case "bomb": config.bombKey = code; keyHandler.setBombKey(code); break;
                    case "arrow": config.arrowKey = code; keyHandler.setArrowKey(code); break;
                    case "grab": config.grabKey = code; keyHandler.setGrabKey(code); break;
                    default: config.pauseKey = code; keyHandler.setPauseKey(code); break;
                }
                config.save();
                rebindAction = null;
            }
            return;
        }

        if (keyHandler.escPressed()) { config.save(); state = GameState.TITLE; return; }
        if (keyHandler.menuLeftPressed()) { settingsTab = (settingsTab + SETTINGS_TABS.length - 1) % SETTINGS_TABS.length; settingsIndex = 0; }
        if (keyHandler.menuRightPressed()) { settingsTab = (settingsTab + 1) % SETTINGS_TABS.length; settingsIndex = 0; }

        String[] labels = currentSettingsLabels();
        if (keyHandler.menuUpPressed()) settingsIndex = (settingsIndex + labels.length - 1) % labels.length;
        if (keyHandler.menuDownPressed()) settingsIndex = (settingsIndex + 1) % labels.length;
        if (keyHandler.enterPressed()) activateSetting(settingsTab, settingsIndex);
    }

    private void activateSetting(int tab, int index) {
        switch (tab) {
            case 0: // AUDIO
                if (index == 0) {
                    config.musicEnabled = !config.musicEnabled;
                    sound.setMusicEnabled(config.musicEnabled);
                } else {
                    config.sfxEnabled = !config.sfxEnabled;
                    sound.setSfxEnabled(config.sfxEnabled);
                }
                config.save();
                break;
            case 1: // VIDEO
                if (index == 0) {
                    config.fullscreen = !config.fullscreen;
                    applyFullscreen();
                } else if (index == 1) {
                    config.screenShake = !config.screenShake;
                } else {
                    config.damageFlash = !config.damageFlash;
                    Player.flashOnHit = config.damageFlash;
                }
                config.save();
                break;
            case 2: // GAMEPLAY
                cycleDifficulty();
                config.save();
                break;
            default: // CONTROLS
                if (index == 0) rebindAction = "attack";
                else if (index == 1) rebindAction = "bomb";
                else if (index == 2) rebindAction = "arrow";
                else if (index == 3) rebindAction = "grab";
                else if (index == 4) rebindAction = "pause";
                else {
                    config.resetControls();
                    applyKeyBindings();
                    config.save();
                }
                // The Enter press that just opened capture mode is still sitting
                // in lastKeyCode; flush it so it isn't mistaken for the new key.
                if (rebindAction != null) keyHandler.consumeLastKeyCode();
                break;
        }
    }

    private void cycleDifficulty() {
        GameConfig.Difficulty[] vals = GameConfig.Difficulty.values();
        config.difficulty = vals[(config.difficulty.ordinal() + 1) % vals.length];
        applyDifficulty();
    }

    private void applyDifficulty() {
        switch (config.difficulty) {
            case EASY: Enemy.hpScale = 0.75; Enemy.damageScale = 0.75; break;
            case HARD: Enemy.hpScale = 1.4; Enemy.damageScale = 1.5; break;
            default: Enemy.hpScale = 1.0; Enemy.damageScale = 1.0; break;
        }
    }

    private void applyKeyBindings() {
        keyHandler.setAttackKey(config.attackKey);
        keyHandler.setBombKey(config.bombKey);
        keyHandler.setArrowKey(config.arrowKey);
        keyHandler.setGrabKey(config.grabKey);
        keyHandler.setPauseKey(config.pauseKey);
    }

    private String settingsValueText(int tab, int index) {
        switch (tab) {
            case 0:
                return index == 0 ? (config.musicEnabled ? "On" : "Off") : (config.sfxEnabled ? "On" : "Off");
            case 1:
                if (index == 0) return config.fullscreen ? "On" : "Off";
                if (index == 1) return config.screenShake ? "On" : "Off";
                return config.damageFlash ? "On" : "Off";
            case 2:
                switch (config.difficulty) {
                    case EASY: return "Easy";
                    case HARD: return "Hard";
                    default: return "Normal";
                }
            default:
                if (rebindAction != null && index == controlsIndexFor(rebindAction)) return "...";
                if (index == 0) return java.awt.event.KeyEvent.getKeyText(config.attackKey);
                if (index == 1) return java.awt.event.KeyEvent.getKeyText(config.bombKey);
                if (index == 2) return java.awt.event.KeyEvent.getKeyText(config.arrowKey);
                if (index == 3) return java.awt.event.KeyEvent.getKeyText(config.grabKey);
                if (index == 4) return java.awt.event.KeyEvent.getKeyText(config.pauseKey);
                return "";
        }
    }

    private int controlsIndexFor(String action) {
        switch (action) {
            case "attack": return 0;
            case "bomb": return 1;
            case "arrow": return 2;
            case "grab": return 3;
            default: return 4;
        }
    }

    private void applyFullscreen() {
        if (ownerFrame == null) return;
        ownerFrame.setExtendedState(config.fullscreen ? JFrame.MAXIMIZED_BOTH : JFrame.NORMAL);
    }

    private void updateMultiplayerMenu() {
        if (keyHandler.escPressed()) { state = GameState.TITLE; return; }
        if (keyHandler.menuUpPressed()) mpIndex = (mpIndex + MP_OPTIONS.length - 1) % MP_OPTIONS.length;
        if (keyHandler.menuDownPressed()) mpIndex = (mpIndex + 1) % MP_OPTIONS.length;
        if (keyHandler.enterPressed()) {
            switch (mpIndex) {
                case 0:
                    net.hostGame(networkSettings.address());
                    state = GameState.MULTIPLAYER_HOST;
                    break;
                case 1:
                    enteringJoinCode = true;
                    joinCodeInput.setLength(0);
                    state = GameState.MULTIPLAYER_JOIN;
                    break;
                default:
                    state = GameState.TITLE;
                    break;
            }
        }
    }

    private void updateMultiplayerHost() {
        if (keyHandler.escPressed()) {
            net.disconnect();
            state = GameState.MULTIPLAYER_MENU;
            return;
        }
        if (net.getStatus() == NetworkClient.Status.PAIRED) {
            startGame();
            multiplayer = true;
            isHost = true;
        }
    }

    private void updateMultiplayerJoin() {
        if (enteringJoinCode) {
            for (char c : keyHandler.consumeTyped()) {
                if (joinCodeInput.length() < 6 && Character.isLetterOrDigit(c)) {
                    joinCodeInput.append(Character.toUpperCase(c));
                }
            }
            if (keyHandler.backspacePressed() && joinCodeInput.length() > 0) {
                joinCodeInput.deleteCharAt(joinCodeInput.length() - 1);
            }
            if (keyHandler.escPressed()) { state = GameState.MULTIPLAYER_MENU; return; }
            if (keyHandler.enterPressed() && joinCodeInput.length() > 0) {
                enteringJoinCode = false;
                net.joinGame(networkSettings.address(), joinCodeInput.toString());
            }
            return;
        }

        if (keyHandler.escPressed()) {
            net.disconnect();
            state = GameState.MULTIPLAYER_MENU;
            return;
        }
        if (net.getStatus() == NetworkClient.Status.PAIRED) {
            startGame();
            multiplayer = true;
            isHost = false;
        } else if (net.getStatus() == NetworkClient.Status.ERROR && keyHandler.enterPressed()) {
            enteringJoinCode = true;
        }
    }

    private void updatePaused() {
        if (keyHandler.pausePressed()) state = GameState.PLAYING;
    }

    private void updateInventory() {
        if (keyHandler.inventoryPressed() || keyHandler.escPressed()) {
            state = GameState.PLAYING;
            return;
        }
        Weapon[] all = Weapon.values();
        if (keyHandler.menuLeftPressed()) invIndex = (invIndex + all.length - 1) % all.length;
        if (keyHandler.menuRightPressed()) invIndex = (invIndex + 1) % all.length;
        if (keyHandler.enterPressed() && player.ownedWeapons.contains(all[invIndex])) {
            player.weapon = all[invIndex];
            sound.playSfx("getItem.mp3");
        }
    }

    private void updateGameOver() {
        if (keyHandler.enterPressed()) {
            net.disconnect();
            multiplayer = false;
            state = GameState.TITLE;
        }
    }

    private void updateWin(double dt) {
        winTimer += dt;
        sound.playMusic("credits.mp3");
        if (winTimer > 1.0 && keyHandler.enterPressed()) {
            net.disconnect();
            multiplayer = false;
            state = GameState.TITLE;
        }
    }

    private void startGame() {
        world = new World();
        currentRoom = world.get(World.START_ROOM);
        currentRoom.visited = true;
        player = new Player(currentRoom.playerStartX, currentRoom.playerStartY, Config.PLAYER_SIZE);
        projectiles.clear();
        bombs.clear();
        popupTimer = 0;
        winTimer = 0;
        bossFanfarePlayed = false;
        carriedBush = null;
        remote.reset();
        remoteHurtCooldown = 0;
        state = GameState.PLAYING;
        sound.playMusic(currentRoom.music);
    }

    private void updatePlaying(double dt) {
        if (keyHandler.pausePressed()) {
            state = GameState.PAUSED;
            return;
        }
        if (keyHandler.inventoryPressed()) {
            state = GameState.INVENTORY;
            invIndex = java.util.Arrays.asList(Weapon.values()).indexOf(player.weapon);
            return;
        }
        if (popupTimer > 0) popupTimer -= dt;
        if (shakeTimer > 0) shakeTimer -= dt;

        if (multiplayer) updateNetworking(dt);

        Rectangle roomBounds = new Rectangle(0, 0, Config.GAME_WIDTH, Config.GAME_HEIGHT);
        player.update(dt, keyHandler, roomBounds);
        resolveSolidCollisions(player, currentRoom.solidRects);
        cornerAssist(dt);

        if (!player.isDead()) {
            if (keyHandler.grabPressed()) {
                if (carriedBush != null) throwCarriedBush();
                else if (!tryOpenChest()) tryGrabBush();
            }
            if (keyHandler.attackPressed() && player.tryStartAttack()) {
                sound.playSfx(SLASH_SFX[(int) (Math.random() * SLASH_SFX.length)]);
            }
            if (!player.carrying && keyHandler.bombPressed() && player.bombs > 0) {
                player.bombs--;
                double bx = player.centerX() - Config.BOMB_SIZE / 2.0 + player.facing.dx * 30;
                double by = player.centerY() - Config.BOMB_SIZE / 2.0 + player.facing.dy * 30;
                bombs.add(new Bomb(bx, by, Config.BOMB_SIZE));
                if (multiplayer && !isHost) net.send("BOM|" + bx + "|" + by);
            }
            if (!player.carrying && keyHandler.arrowPressed() && player.arrows > 0) {
                player.arrows--;
                double ax = player.centerX() - Config.PROJECTILE_SIZE / 2.0;
                double ay = player.centerY() - Config.PROJECTILE_SIZE / 2.0;
                projectiles.add(new Projectile(ax, ay, player.facing, Config.PROJECTILE_SIZE));
                sound.playSfx("bowArrow.mp3");
                if (multiplayer && !isHost) net.send("ARW|" + ax + "|" + ay + "|" + player.facing.ordinal());
            }
        }

        Rectangle attackHitbox = player.getAttackHitbox();
        if (attackHitbox != null) {
            if (multiplayer && !isHost) {
                net.send("ATK|" + attackHitbox.x + "|" + attackHitbox.y + "|" + attackHitbox.width + "|" + attackHitbox.height);
            } else {
                applyAttackHitbox(attackHitbox, player.centerX(), player.centerY(), player.weapon.damage);
            }
        }

        boolean simulateWorld = !multiplayer || isHost;

        if (simulateWorld) {
            for (Enemy e : currentRoom.enemies) {
                if (!e.alive) continue;
                e.update(dt, player.centerX(), player.centerY(), roomBounds);
                resolveSolidCollisions(e, currentRoom.solidRects);

                if (e.isThreat() && !player.isInvulnerable() && !player.isDead() && e.bounds().intersects(player.bounds())) {
                    player.takeDamage(e.contactDamage, e.centerX(), e.centerY());
                    sound.playSfx("linkHurt.mp3");
                    triggerShake(4, 0.25);
                }
                if (!e.alive && !e.deathHandled) {
                    e.deathHandled = true;
                    sound.playSfx("enemyDie.mp3");
                    maybeDropLoot(e.centerX() - Config.PICKUP_SIZE / 2.0, e.centerY() - Config.PICKUP_SIZE / 2.0);
                }
            }
            separateEnemies();

            for (Iterator<Projectile> it = projectiles.iterator(); it.hasNext(); ) {
                Projectile p = it.next();
                p.update(dt);
                if (p.x < -60 || p.x > Config.GAME_WIDTH + 60 || p.y < -60 || p.y > Config.GAME_HEIGHT + 60) {
                    it.remove();
                    continue;
                }
                for (Enemy e : currentRoom.enemies) {
                    if (e.alive && p.bounds().intersects(e.bounds())) {
                        e.takeDamage(p.damage, p.x, p.y);
                        sound.playSfx("enemyHit.mp3");
                        it.remove();
                        break;
                    }
                }
            }

            for (Iterator<Bomb> it = bombs.iterator(); it.hasNext(); ) {
                Bomb b = it.next();
                boolean wasExploded = b.exploded;
                b.update(dt);
                if (b.exploded && !wasExploded) { sound.playSfx("bombExplode.mp3"); triggerShake(6, 0.3); }
                if (b.exploded && !b.dealtDamage) {
                    b.dealtDamage = true;
                    for (Enemy e : currentRoom.enemies) {
                        if (e.alive && Math.hypot(e.centerX() - b.centerX(), e.centerY() - b.centerY()) < Bomb.EXPLOSION_RADIUS) {
                            e.takeDamage(b.damage, b.centerX(), b.centerY());
                        }
                    }
                }
                if (!b.alive) it.remove();
            }
        } else {
            // joiner: cosmetic-only local bombs/projectiles (host owns real damage via BOM/ARW requests)
            for (Iterator<Projectile> it = projectiles.iterator(); it.hasNext(); ) {
                Projectile p = it.next();
                p.update(dt);
                if (p.x < -60 || p.x > Config.GAME_WIDTH + 60 || p.y < -60 || p.y > Config.GAME_HEIGHT + 60) it.remove();
            }
            for (Iterator<Bomb> it = bombs.iterator(); it.hasNext(); ) {
                Bomb b = it.next();
                b.update(dt);
                if (!b.alive) it.remove();
            }
        }

        for (Iterator<Pickup> it = currentRoom.pickups.iterator(); it.hasNext(); ) {
            Pickup p = it.next();
            if (p.collected) continue;
            p.update(dt);
            if (p.bounds().intersects(player.bounds())) {
                applyPickup(p);
                p.collected = true;
                if (multiplayer && !isHost) {
                    // joiner picked it up locally for feel; host's next broadcast will confirm/own it
                }
            }
        }
        for (Bush b : currentRoom.bushes) b.update(dt);
        updateCarriedBushPosition();
        if (simulateWorld) checkThrownBushCollisions();

        if (simulateWorld) {
            checkDoorTransition();
            checkRoomTransition();
        }
        checkBossEncounter();
        // A carried bush belongs to the room it was lifted in; leaving that
        // room (any of the transitions above) strands it there instead of
        // letting it tag along.
        if (carriedBush != null && !currentRoom.bushes.contains(carriedBush)) {
            carriedBush.carried = false;
            carriedBush = null;
            player.carrying = false;
        }

        if (multiplayer && isHost) hostBroadcast(dt);

        if (player.isDead() && player.deathAnimDone) {
            sound.stopMusic();
            sound.playSfx("killed.mp3");
            state = GameState.GAME_OVER;
        }
    }

    /** Applies a melee swing to the shared world - called for the host's own
     *  swing (with the equipped weapon's damage), and for an ATK request
     *  relayed from a joining peer (fixed at 1 - weapons aren't networked). */
    private void applyAttackHitbox(Rectangle hitbox, double fromX, double fromY, int damage) {
        for (Enemy e : currentRoom.enemies) {
            if (e.alive && hitbox.intersects(e.bounds())) {
                int before = e.hp;
                e.takeDamage(damage, fromX, fromY);
                if (e.hp != before || !e.alive) sound.playSfx("enemyHit.mp3");
            }
        }
        for (Bush b : currentRoom.bushes) {
            if (b.alive && !b.carried && !b.thrown && hitbox.intersects(b.bounds())) {
                b.cut();
                sound.playSfx("bushCut.mp3");
                if (Math.random() < 0.4) {
                    currentRoom.pickups.add(new Pickup(Pickup.Type.RUPEE, b.x, b.y, Config.PICKUP_SIZE));
                }
            }
        }
    }

    /** Grab hotkey beside a closed chest: open it and roll a random reward -
     *  a new weapon if there's one left to find, otherwise supplies. */
    private boolean tryOpenChest() {
        Rectangle reach = grabReachRectangle();
        for (Chest chest : currentRoom.chests) {
            if (chest.opened || !reach.intersects(chest.bounds())) continue;
            chest.opened = true;
            sound.playSfx("getItem.mp3");
            popupText = rollChestLoot();
            popupTimer = 3;
            return true;
        }
        return false;
    }

    private String rollChestLoot() {
        double r = Math.random();
        if (r < 0.35) {
            List<Weapon> unowned = new ArrayList<>();
            for (Weapon w : Weapon.values()) if (!player.ownedWeapons.contains(w)) unowned.add(w);
            if (!unowned.isEmpty()) {
                Weapon found = unowned.get((int) (Math.random() * unowned.size()));
                player.ownedWeapons.add(found);
                return "You found the " + found.label + "! (Tab to equip)";
            }
            r = 0.5 + Math.random() * 0.5; // all weapons owned: fall through to supplies
        }
        if (r < 0.5) { player.heal(2); return "You found a stash of hearts!"; }
        if (r < 0.68) { player.bombs += 4; return "You found 4 bombs!"; }
        if (r < 0.85) { player.arrows += 8; return "You found 8 arrows!"; }
        int rupees = 10 + (int) (Math.random() * 16);
        player.rupees += rupees;
        return "You found " + rupees + " rupees!";
    }

    /** Grab hotkey: lift a bush directly in front of the player (ALttP-style
     *  reach, smaller than the sword's) to carry it overhead. */
    private void tryGrabBush() {
        Rectangle reach = grabReachRectangle();
        for (Bush b : currentRoom.bushes) {
            if (!b.alive || b.carried || b.thrown) continue;
            if (!reach.intersects(b.bounds())) continue;
            if (!player.tryStartGrabAnim()) return;
            b.grab();
            carriedBush = b;
            player.carrying = true;
            sound.playSfx("bushCut.mp3");
            return;
        }
    }

    private void throwCarriedBush() {
        if (carriedBush == null) return;
        carriedBush.throwFrom(carriedBush.x, carriedBush.y, player.facing.dx, player.facing.dy, THROW_SPEED);
        carriedBush = null;
        player.carrying = false;
        sound.playSfx("bowArrow.mp3");
    }

    private Rectangle grabReachRectangle() {
        int reach = (int) GRAB_REACH;
        switch (player.facing) {
            case UP: return new Rectangle((int) player.x, (int) (player.y - reach), player.width, reach + 10);
            case DOWN: return new Rectangle((int) player.x, (int) (player.y + player.height - 10), player.width, reach + 10);
            case LEFT: return new Rectangle((int) (player.x - reach), (int) player.y, reach + 10, player.height);
            default: return new Rectangle((int) (player.x + player.width - 10), (int) player.y, reach + 10, player.height);
        }
    }

    /** Keeps the carried bush pinned above the player's head every frame
     *  instead of sitting at its last in-room position. */
    private void updateCarriedBushPosition() {
        if (carriedBush == null) return;
        carriedBush.x = player.x + (player.width - carriedBush.width) / 2.0;
        carriedBush.y = player.y - carriedBush.height * 0.65;
    }

    /** A thrown bush breaks on the first enemy or wall it touches, dealing
     *  damage to the enemy if it hit one. */
    private void checkThrownBushCollisions() {
        for (Bush b : currentRoom.bushes) {
            if (!b.thrown) continue;
            boolean hitEnemy = false;
            for (Enemy e : currentRoom.enemies) {
                if (e.alive && b.bounds().intersects(e.bounds())) {
                    e.takeDamage(2, b.centerX(), b.centerY());
                    sound.playSfx("enemyHit.mp3");
                    maybeDropLoot(b.x, b.y);
                    hitEnemy = true;
                    break;
                }
            }
            if (hitEnemy) {
                b.thrown = false;
                b.alive = false;
                continue;
            }
            for (Rectangle solid : currentRoom.solidRects) {
                if (b.bounds().intersects(solid)) {
                    b.thrown = false;
                    b.alive = false;
                    sound.playSfx("bushCut.mp3");
                    break;
                }
            }
        }
    }

    // ------------------------------------------------------------ networking

    private void updateNetworking(double dt) {
        if (net.getStatus() != NetworkClient.Status.PAIRED) {
            if (multiplayer && (net.getStatus() == NetworkClient.Status.DISCONNECTED)) {
                multiplayer = false;
                popupText = "Your friend disconnected.";
                popupTimer = 3;
            }
            return;
        }

        String line;
        while ((line = net.poll()) != null) {
            handleNetLine(line);
        }

        netSendTimer += dt;
        if (netSendTimer >= 1.0 / 30.0) {
            netSendTimer = 0;
            net.send("P|" + player.x + "|" + player.y + "|" + player.facing.ordinal() + "|"
                    + player.anim.ordinal() + "|" + player.getAnimFrame() + "|" + player.health);
        }

        if (isHost) {
            remoteHurtCooldown -= dt;
            Rectangle remoteBounds = new Rectangle((int) remote.x, (int) remote.y, Config.PLAYER_SIZE, Config.PLAYER_SIZE);
            if (remote.everReceived && remoteHurtCooldown <= 0) {
                for (Enemy e : currentRoom.enemies) {
                    if (e.isThreat() && e.bounds().intersects(remoteBounds)) {
                        net.send("HURT|" + e.contactDamage + "|" + e.centerX() + "|" + e.centerY());
                        remoteHurtCooldown = Player.INVULN_TIME;
                        break;
                    }
                }
            }
        }
    }

    private void hostBroadcast(double dt) {
        netBroadcastTimer += dt;
        if (netBroadcastTimer < 1.0 / 20.0) return;
        netBroadcastTimer = 0;

        net.send("ROOM|" + currentRoom.id);
        for (int i = 0; i < currentRoom.enemies.size(); i++) {
            Enemy e = currentRoom.enemies.get(i);
            net.send("ENEMY|" + i + "|" + e.type + "|" + e.x + "|" + e.y + "|" + e.hp + "|" + e.alive + "|" + e.dormant);
        }
        for (int i = 0; i < currentRoom.pickups.size(); i++) {
            Pickup p = currentRoom.pickups.get(i);
            net.send("PICKUP|" + i + "|" + p.type + "|" + p.x + "|" + p.y + "|" + p.collected);
        }
        for (int i = 0; i < currentRoom.bushes.size(); i++) {
            Bush b = currentRoom.bushes.get(i);
            net.send("BUSH|" + i + "|" + b.alive);
        }
    }

    private void handleNetLine(String line) {
        String[] parts = line.split("\\|");
        if (parts.length == 0) return;
        try {
            switch (parts[0]) {
                case "P":
                    remote.x = Double.parseDouble(parts[1]);
                    remote.y = Double.parseDouble(parts[2]);
                    remote.facing = Direction.values()[Integer.parseInt(parts[3])];
                    remote.anim = Player.Anim.values()[Integer.parseInt(parts[4])];
                    remote.animFrame = Integer.parseInt(parts[5]);
                    remote.health = Integer.parseInt(parts[6]);
                    remote.everReceived = true;
                    break;
                case "ROOM": {
                    String roomId = parts[1];
                    if (!roomId.equals(currentRoom.id)) {
                        currentRoom = world.get(roomId);
                        player.x = currentRoom.playerStartX;
                        player.y = currentRoom.playerStartY;
                    }
                    break;
                }
                case "ENEMY": {
                    int idx = Integer.parseInt(parts[1]);
                    if (idx < currentRoom.enemies.size()) {
                        Enemy e = currentRoom.enemies.get(idx);
                        boolean wasAlive = e.alive;
                        e.x = Double.parseDouble(parts[3]);
                        e.y = Double.parseDouble(parts[4]);
                        e.hp = Integer.parseInt(parts[5]);
                        e.alive = Boolean.parseBoolean(parts[6]);
                        e.dormant = Boolean.parseBoolean(parts[7]);
                        if (wasAlive && !e.alive) sound.playSfx("enemyDie.mp3");
                    }
                    break;
                }
                case "PICKUP": {
                    int idx = Integer.parseInt(parts[1]);
                    Pickup.Type type = Pickup.Type.valueOf(parts[2]);
                    double px = Double.parseDouble(parts[3]);
                    double py = Double.parseDouble(parts[4]);
                    boolean collected = Boolean.parseBoolean(parts[5]);
                    if (idx == currentRoom.pickups.size()) {
                        currentRoom.pickups.add(new Pickup(type, px, py, Config.PICKUP_SIZE));
                    }
                    if (idx < currentRoom.pickups.size()) {
                        currentRoom.pickups.get(idx).collected = collected;
                    }
                    break;
                }
                case "BUSH": {
                    int idx = Integer.parseInt(parts[1]);
                    if (idx < currentRoom.bushes.size()) {
                        currentRoom.bushes.get(idx).alive = Boolean.parseBoolean(parts[2]);
                    }
                    break;
                }
                case "ATK": {
                    Rectangle hitbox = new Rectangle(
                            (int) Double.parseDouble(parts[1]), (int) Double.parseDouble(parts[2]),
                            (int) Double.parseDouble(parts[3]), (int) Double.parseDouble(parts[4]));
                    applyAttackHitbox(hitbox, remote.x, remote.y, 1);
                    break;
                }
                case "BOM":
                    bombs.add(new Bomb(Double.parseDouble(parts[1]), Double.parseDouble(parts[2]), Config.BOMB_SIZE));
                    break;
                case "ARW": {
                    Direction dir = Direction.values()[Integer.parseInt(parts[3])];
                    projectiles.add(new Projectile(Double.parseDouble(parts[1]), Double.parseDouble(parts[2]), dir, Config.PROJECTILE_SIZE));
                    break;
                }
                case "HURT":
                    player.takeDamage(Integer.parseInt(parts[1]), Double.parseDouble(parts[2]), Double.parseDouble(parts[3]));
                    sound.playSfx("linkHurt.mp3");
                    triggerShake(4, 0.25);
                    break;
                default:
                    break;
            }
        } catch (Exception ignored) {
            // malformed/partial line - drop it, next snapshot will resync
        }
    }

    private static class RemotePeer {
        double x, y;
        Direction facing = Direction.DOWN;
        Player.Anim anim = Player.Anim.WALK;
        int animFrame = 0;
        int health = 5;
        boolean everReceived = false;

        void reset() {
            everReceived = false;
            health = 5;
        }
    }

    /** ALttP-style corner cutting: when the player pushes straight into the
     *  corner of a solid and only barely overlaps it, slide them along the
     *  wall around the corner instead of stopping them dead. */
    private void cornerAssist(double dt) {
        if (player.isDead() || player.isAttacking()) return;
        int ix = (keyHandler.right() ? 1 : 0) - (keyHandler.left() ? 1 : 0);
        int iy = (keyHandler.down() ? 1 : 0) - (keyHandler.up() ? 1 : 0);
        if ((ix == 0) == (iy == 0)) return; // exactly one axis held

        Rectangle b = player.bounds();
        Rectangle probe = new Rectangle(b.x + ix * 3, b.y + iy * 3, b.width, b.height);
        Rectangle hit = null;
        for (Rectangle s : currentRoom.solidRects) {
            if (probe.intersects(s)) {
                if (hit != null) return; // wedged between two solids: no assist
                hit = s;
            }
        }
        if (hit == null) return;

        double nudge = Player.SPEED * 0.85 * dt;
        if (ix != 0) {
            int overlapTop = (b.y + b.height) - hit.y;          // our bottom past their top
            int overlapBottom = (hit.y + hit.height) - b.y;     // their bottom past our top
            int limit = (int) (b.height * 0.45);
            if (overlapTop > 0 && overlapTop <= limit) player.y -= Math.min(nudge, overlapTop);
            else if (overlapBottom > 0 && overlapBottom <= limit) player.y += Math.min(nudge, overlapBottom);
        } else {
            int overlapLeft = (b.x + b.width) - hit.x;
            int overlapRight = (hit.x + hit.width) - b.x;
            int limit = (int) (b.width * 0.45);
            if (overlapLeft > 0 && overlapLeft <= limit) player.x -= Math.min(nudge, overlapLeft);
            else if (overlapRight > 0 && overlapRight <= limit) player.x += Math.min(nudge, overlapRight);
        }
    }

    /** Keeps enemies from stacking into a single blob when they all chase the
     *  same target: overlapping pairs get pushed gently apart. */
    private void separateEnemies() {
        List<Enemy> es = currentRoom.enemies;
        for (int i = 0; i < es.size(); i++) {
            Enemy a = es.get(i);
            if (!a.alive) continue;
            for (int j = i + 1; j < es.size(); j++) {
                Enemy b = es.get(j);
                if (!b.alive) continue;
                double dx = b.centerX() - a.centerX();
                double dy = b.centerY() - a.centerY();
                double dist = Math.hypot(dx, dy);
                double minDist = (a.width + b.width) / 2.0 * 0.75;
                if (dist >= minDist || dist < 0.01) continue;
                double push = (minDist - dist) / 2;
                double nx = dx / dist, ny = dy / dist;
                a.x -= nx * push;
                a.y -= ny * push;
                b.x += nx * push;
                b.y += ny * push;
            }
        }
    }

    /** Walk-in doorways (house door, cave mouths): stepping into one teleports
     *  the player to a spawn point inside the target room. */
    private void checkDoorTransition() {
        for (Door d : currentRoom.doors) {
            if (!d.bounds.intersects(player.bounds())) continue;
            Room next = world.get(d.targetRoomId);
            if (next == null) return;
            currentRoom = next;
            currentRoom.visited = true;
            player.x = d.spawnX;
            player.y = d.spawnY;
            playRoomMusic();
            return;
        }
    }

    private void playRoomMusic() {
        boolean inBossRoom = false;
        for (String id : BOSS_ROOMS) {
            if (id.equals(currentRoom.id)) { inBossRoom = true; break; }
        }
        if (inBossRoom && bossAlive()) {
            sound.playMusic("boss-bgm.mp3");
        } else {
            sound.playMusic(currentRoom.music);
        }
    }

    /** Pushes an entity back out of any solid room-collision rectangle it is
     *  overlapping, resolving along whichever axis has the least overlap. */
    private void resolveSolidCollisions(entity.Entity e, List<Rectangle> solids) {
        for (Rectangle solid : solids) {
            Rectangle b = e.bounds();
            Rectangle inter = b.intersection(solid);
            if (inter.isEmpty()) continue;
            if (inter.width < inter.height) {
                e.x += (b.x < solid.x) ? -inter.width : inter.width;
            } else {
                e.y += (b.y < solid.y) ? -inter.height : inter.height;
            }
        }
    }

    private void maybeDropLoot(double x, double y) {
        double r = Math.random();
        if (r < 0.15) currentRoom.pickups.add(new Pickup(Pickup.Type.HEART, x, y, Config.PICKUP_SIZE));
        else if (r < 0.55) currentRoom.pickups.add(new Pickup(Pickup.Type.RUPEE, x, y, Config.PICKUP_SIZE));
    }

    private void applyPickup(Pickup p) {
        switch (p.type) {
            case RUPEE: player.rupees++; sound.playSfx("getRupee.mp3"); break;
            case HEART: player.heal(1); sound.playSfx("getItem.mp3"); break;
            case BOMB_AMMO: player.bombs += 3; sound.playSfx("getItem.mp3"); break;
            case ARROW_AMMO: player.arrows += 5; sound.playSfx("getItem.mp3"); break;
            case FAIRY:
                player.heal(player.maxHealth);
                sound.playSfx("fanfare.mp3");
                popupText = "A fairy fully restored your health!";
                popupTimer = 3;
                break;
        }
    }

    private void checkRoomTransition() {
        Direction dir = null;
        if (player.x <= 0) dir = Direction.LEFT;
        else if (player.x + player.width >= Config.GAME_WIDTH) dir = Direction.RIGHT;
        else if (player.y <= 0) dir = Direction.UP;
        else if (player.y + player.height >= Config.GAME_HEIGHT) dir = Direction.DOWN;
        if (dir == null) return;

        Exit exit = currentRoom.exits.get(dir);
        if (exit == null) return;

        double frac = (dir == Direction.UP || dir == Direction.DOWN)
                ? (player.centerX() / Config.GAME_WIDTH)
                : (player.centerY() / Config.GAME_HEIGHT);
        if (frac < exit.gateStart || frac > exit.gateEnd) return;

        Room next = world.get(exit.targetRoomId);
        if (next == null) return;
        currentRoom = next;
        currentRoom.visited = true;

        switch (dir) {
            case UP: player.y = Config.GAME_HEIGHT - player.height - 9; break;
            case DOWN: player.y = 9; break;
            case LEFT: player.x = Config.GAME_WIDTH - player.width - 9; break;
            case RIGHT: player.x = 9; break;
        }

        playRoomMusic();
    }

    // The final dungeon is a 4-fight gauntlet of increasingly tough boss
    // rooms (see hpMult/dmgMult on each kerkerN.tmx's BOSS spawn); only
    // clearing the last one reaches the win screen.
    private static final String[] BOSS_ROOMS = {"kerker", "kerker2", "kerker3", "kerker4"};

    private boolean bossAlive() {
        for (Enemy e : currentRoom.enemies) {
            if (e.type == Enemy.EnemyType.BOSS && e.alive) return true;
        }
        return false;
    }

    private void checkBossEncounter() {
        int idx = -1;
        for (int i = 0; i < BOSS_ROOMS.length; i++) {
            if (BOSS_ROOMS[i].equals(currentRoom.id)) { idx = i; break; }
        }
        if (idx < 0) return;
        boolean bossPresent = false;
        boolean bossAlive = false;
        for (Enemy e : currentRoom.enemies) {
            if (e.type == Enemy.EnemyType.BOSS) {
                bossPresent = true;
                if (e.alive) bossAlive = true;
            }
        }
        if (!bossPresent || bossAlive || bossFanfarePlayed) return;

        bossFanfarePlayed = true;
        sound.stopMusic();
        sound.playSfx("fanfare.mp3");
        if (idx + 1 < BOSS_ROOMS.length) {
            currentRoom = world.get(BOSS_ROOMS[idx + 1]);
            currentRoom.visited = true;
            player.x = currentRoom.playerStartX;
            player.y = currentRoom.playerStartY;
            bossFanfarePlayed = false;
            popupText = "Boss defeated! A tougher foe awaits...";
            popupTimer = 3;
            playRoomMusic();
        } else {
            state = GameState.WIN;
            winTimer = 0;
        }
    }

    // ---------------------------------------------------------------- render

    // Game logic always renders at this fixed logical resolution; the window
    // itself can be freely resized (or run at 1920x1080+) and the result is
    // scaled - with letterbox bars - to fit. Actual drawing happens through
    // an active-rendering BufferStrategy rather than Swing's paint queue so
    // the loop isn't capped and can track high-refresh-rate displays.
    private final BufferedImage canvasImg = new BufferedImage(PANEL_WIDTH, PANEL_HEIGHT, BufferedImage.TYPE_INT_ARGB);

    private void render() {
        BufferStrategy bs = getBufferStrategy();
        if (bs == null) {
            try {
                createBufferStrategy(3);
            } catch (IllegalStateException ignored) {
                // component not displayable yet
            }
            return;
        }

        Graphics2D cg = canvasImg.createGraphics();
        cg.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_NEAREST_NEIGHBOR);
        switch (state) {
            case TITLE: renderTitle(cg); break;
            case CONTROLS: renderControls(cg); break;
            case SETTINGS: renderSettings(cg); break;
            case MULTIPLAYER_MENU: renderMultiplayerMenu(cg); break;
            case MULTIPLAYER_HOST: renderMultiplayerHost(cg); break;
            case MULTIPLAYER_JOIN: renderMultiplayerJoin(cg); break;
            case PLAYING: renderPlaying(cg); break;
            case PAUSED:
                renderPlaying(cg);
                renderPauseOverlay(cg);
                break;
            case INVENTORY:
                renderPlaying(cg);
                renderInventoryOverlay(cg);
                break;
            case GAME_OVER: renderGameOver(cg); break;
            case WIN: renderWin(cg); break;
        }
        cg.dispose();

        do {
            Graphics2D g = (Graphics2D) bs.getDrawGraphics();
            try {
                g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_NEAREST_NEIGHBOR);
                int w = getWidth(), h = getHeight();
                // Aspect-correct "contain" scaling: the room/HUD are a fixed single
                // screen with no camera, so cropping would hide gameplay (enemies,
                // exits, the HUD itself) on non-matching window shapes. Whatever
                // margin is left over is filled with a themed vignette + gold frame
                // instead of flat black so it reads as deliberate framing.
                double scale = Math.min(w / (double) PANEL_WIDTH, h / (double) PANEL_HEIGHT);
                int drawW = (int) (PANEL_WIDTH * scale), drawH = (int) (PANEL_HEIGHT * scale);
                int offX = (w - drawW) / 2, offY = (h - drawH) / 2;

                float radius = (float) Math.max(w, h) * 0.75f;
                g.setPaint(new java.awt.RadialGradientPaint(
                        w / 2f, h / 2f, radius,
                        new float[]{0f, 1f},
                        new Color[]{new Color(24, 26, 46), new Color(4, 4, 10)}));
                g.fillRect(0, 0, w, h);

                g.drawImage(canvasImg, offX, offY, drawW, drawH, null);
                g.setColor(RetroUI.BORDER_GOLD_DARK);
                g.drawRect(offX - 1, offY - 1, drawW + 1, drawH + 1);
            } finally {
                g.dispose();
            }
            bs.show();
        } while (bs.contentsLost());
        java.awt.Toolkit.getDefaultToolkit().sync();
    }

    private void drawMapBackdrop(Graphics2D g, float alpha) {
        g.setColor(new Color(10, 10, 18));
        g.fillRect(0, 0, PANEL_WIDTH, PANEL_HEIGHT);
        BufferedImage backdrop = Assets.get("hyrule.png");
        g.setComposite(java.awt.AlphaComposite.getInstance(java.awt.AlphaComposite.SRC_OVER, alpha));
        g.drawImage(backdrop, 0, 0, PANEL_WIDTH, PANEL_HEIGHT, null);
        g.setComposite(java.awt.AlphaComposite.getInstance(java.awt.AlphaComposite.SRC_OVER, 1f));
    }

    private void drawCenteredMenuBackdrop(Graphics2D g, String title) {
        drawMapBackdrop(g, 0.22f);
        g.setFont(RetroUI.FONT_HEADING);
        int tw = g.getFontMetrics().stringWidth(title);
        RetroUI.drawShadowedText(g, title, PANEL_WIDTH / 2 - tw / 2, 117, RetroUI.TEXT_SELECTED);
        // thin gold accent rule under the heading instead of a boxed banner
        g.setColor(RetroUI.ACCENT);
        g.fillRoundRect(PANEL_WIDTH / 2 - tw / 2 - 12, 135, tw + 24, 4, 4, 4);
    }

    private void drawShadowedText(Graphics2D g, String text, int x, int y, Color color) {
        RetroUI.drawShadowedText(g, text, x, y, color);
    }

    /** Draws a vertical list of menu rows with a gold pill highlight behind
     *  the selected one. Plain lists (valueText == null) center each label;
     *  settings-style lists place the label on the left and its current value
     *  right-aligned in the same row. Returns the y after the last row. */
    private int drawMenuList(Graphics2D g, String[] labels, int selected, int centerX, int startY, int gap, java.util.function.IntFunction<String> valueText) {
        g.setFont(RetroUI.FONT_MENU);
        java.awt.FontMetrics lfm = g.getFontMetrics();
        if (valueText == null) {
            int maxW = 0;
            for (String label : labels) maxW = Math.max(maxW, lfm.stringWidth(label));
            for (int i = 0; i < labels.length; i++) {
                int ly = startY + i * gap;
                boolean sel = i == selected;
                if (sel) RetroUI.drawSelectionPill(g, centerX - maxW / 2 - 45, ly - lfm.getAscent() - 4, maxW + 90, lfm.getAscent() + 22);
                drawShadowedText(g, labels[i], centerX - lfm.stringWidth(labels[i]) / 2, ly, sel ? RetroUI.TEXT_SELECTED : RetroUI.TEXT_NORMAL);
            }
            return startY + labels.length * gap;
        }

        java.awt.FontMetrics vfm = g.getFontMetrics(RetroUI.FONT_VALUE);
        int maxLabelW = 0, maxValueW = 0;
        String[] values = new String[labels.length];
        for (int i = 0; i < labels.length; i++) {
            values[i] = valueText.apply(i);
            if (values[i] == null) values[i] = "";
            maxLabelW = Math.max(maxLabelW, lfm.stringWidth(labels[i]));
            maxValueW = Math.max(maxValueW, vfm.stringWidth(values[i]));
        }
        int rowW = Math.max(460, maxLabelW + 60 + maxValueW);
        int left = centerX - rowW / 2, right = centerX + rowW / 2;
        for (int i = 0; i < labels.length; i++) {
            int ly = startY + i * gap;
            boolean sel = i == selected;
            if (sel) RetroUI.drawSelectionPill(g, left - 30, ly - lfm.getAscent() - 4, rowW + 60, lfm.getAscent() + 22);
            g.setFont(RetroUI.FONT_MENU);
            drawShadowedText(g, labels[i], left, ly, sel ? RetroUI.TEXT_SELECTED : RetroUI.TEXT_NORMAL);
            if (!values[i].isEmpty()) {
                g.setFont(RetroUI.FONT_VALUE);
                drawShadowedText(g, values[i], right - vfm.stringWidth(values[i]), ly - 2, sel ? RetroUI.ACCENT : RetroUI.TEXT_DIM);
            }
        }
        return startY + labels.length * gap;
    }

    private void renderTitle(Graphics2D g) {
        drawMapBackdrop(g, 1f);
        g.setColor(new Color(4, 6, 14, 175));
        g.fillRect(0, 0, PANEL_WIDTH, PANEL_HEIGHT);
        // vignette pulls the eye to the centered title/menu column
        g.setPaint(new java.awt.RadialGradientPaint(
                PANEL_WIDTH / 2f, PANEL_HEIGHT / 2.4f, PANEL_WIDTH * 0.62f,
                new float[]{0f, 1f},
                new Color[]{new Color(0, 0, 0, 0), new Color(2, 3, 8, 190)}));
        g.fillRect(0, 0, PANEL_WIDTH, PANEL_HEIGHT);

        RetroUI.drawTriforce(g, PANEL_WIDTH / 2, 60, 90);

        g.setFont(RetroUI.FONT_TITLE);
        String title = "TRIFORCE ROYALE";
        int titleW = g.getFontMetrics().stringWidth(title);
        int tx = PANEL_WIDTH / 2 - titleW / 2;
        g.setColor(new Color(0, 0, 0, 200));
        g.drawString(title, tx + 6, 279);
        g.setColor(new Color(120, 20, 20));
        g.drawString(title, tx + 3, 276);
        g.setPaint(new GradientPaint(0, 200, new Color(255, 230, 140), 0, 275, new Color(212, 160, 60)));
        g.drawString(title, tx, 273);

        g.setFont(RetroUI.FONT_SMALL);
        g.setColor(RetroUI.TEXT_DIM);
        String subtitle = "an original 2D adventure";
        g.drawString(subtitle, PANEL_WIDTH / 2 - g.getFontMetrics().stringWidth(subtitle) / 2, 318);

        int panelW = 540, panelH = TITLE_OPTIONS.length * 78 + 54;
        int panelX = PANEL_WIDTH / 2 - panelW / 2, panelY = 390;
        RetroUI.drawPanel(g, panelX, panelY, panelW, panelH);
        drawMenuList(g, TITLE_OPTIONS, titleIndex, PANEL_WIDTH / 2, panelY + 69, 78, null);

        RetroUI.drawHintBar(g, PANEL_WIDTH / 2, PANEL_HEIGHT - 48, "W/S or Up/Down to select - Enter to confirm");
    }

    private void renderControls(Graphics2D g) {
        drawMapBackdrop(g, 0.18f);
        int margin = 36;
        RetroUI.drawPanel(g, margin, margin, PANEL_WIDTH - margin * 2, PANEL_HEIGHT - margin * 2);
        int inset = margin + 21;
        g.drawImage(Assets.get("help-menu.png"), inset, inset, PANEL_WIDTH - inset * 2, PANEL_HEIGHT - inset * 2, null);
    }

    private void renderSettings(Graphics2D g) {
        drawCenteredMenuBackdrop(g, "SETTINGS");

        // segmented pill tab bar: selected tab is a solid gold pill with dark
        // text, the rest sit as quiet translucent chips
        g.setFont(RetroUI.pixel(16f));
        java.awt.FontMetrics tfm = g.getFontMetrics();
        int tabH = 44, tabGap = 12;
        int[] tabW = new int[SETTINGS_TABS.length];
        int totalW = -tabGap;
        for (int i = 0; i < SETTINGS_TABS.length; i++) {
            tabW[i] = tfm.stringWidth(SETTINGS_TABS[i]) + 48;
            totalW += tabW[i] + tabGap;
        }
        int tabY = 168;
        int tx = PANEL_WIDTH / 2 - totalW / 2;
        for (int i = 0; i < SETTINGS_TABS.length; i++) {
            boolean sel = i == settingsTab;
            if (sel) {
                g.setColor(RetroUI.ACCENT);
                g.fillRoundRect(tx, tabY, tabW[i], tabH, tabH, tabH);
                g.setColor(new Color(24, 18, 4));
            } else {
                RetroUI.drawChip(g, tx, tabY, tabW[i], tabH);
                g.setColor(RetroUI.TEXT_DIM);
            }
            g.drawString(SETTINGS_TABS[i], tx + 24, tabY + tabH / 2 + tfm.getAscent() / 2 - 2);
            tx += tabW[i] + tabGap;
        }

        String[] labels = currentSettingsLabels();
        int panelW = 720, panelH = labels.length * 63 + 66;
        int panelX = PANEL_WIDTH / 2 - panelW / 2, panelY = 246;
        RetroUI.drawPanel(g, panelX, panelY, panelW, panelH);
        drawMenuList(g, labels, settingsIndex, PANEL_WIDTH / 2, panelY + 63, 63, i -> settingsValueText(settingsTab, i));

        if (rebindAction != null) {
            int bw = 480, bh = 120;
            int bx = PANEL_WIDTH / 2 - bw / 2, by = panelY + panelH / 2 - bh / 2;
            RetroUI.drawPanel(g, bx, by, bw, bh);
            g.setFont(RetroUI.pixel(20f));
            String msg = "Press any key...";
            drawShadowedText(g, msg, PANEL_WIDTH / 2 - g.getFontMetrics().stringWidth(msg) / 2, by + 54, RetroUI.TEXT_SELECTED);
            g.setFont(RetroUI.FONT_SMALL);
            String cancelHint = "Esc to cancel";
            drawShadowedText(g, cancelHint, PANEL_WIDTH / 2 - g.getFontMetrics().stringWidth(cancelHint) / 2, by + 90, RetroUI.TEXT_DIM);
        }

        RetroUI.drawHintBar(g, PANEL_WIDTH / 2, PANEL_HEIGHT - 48, "A/D switch tabs - Enter to toggle - Esc to save & back");
    }

    private void renderMultiplayerMenu(Graphics2D g) {
        drawCenteredMenuBackdrop(g, "MULTIPLAYER");
        int panelW = 540, panelH = MP_OPTIONS.length * 75 + 54;
        int panelX = PANEL_WIDTH / 2 - panelW / 2, panelY = 255;
        RetroUI.drawPanel(g, panelX, panelY, panelW, panelH);
        drawMenuList(g, MP_OPTIONS, mpIndex, PANEL_WIDTH / 2, panelY + 66, 75, null);

        g.setFont(RetroUI.FONT_SMALL);
        g.setColor(RetroUI.TEXT_DIM);
        String relay = "Relay server: " + networkSettings.address() + "  (config.conf)";
        g.drawString(relay, PANEL_WIDTH / 2 - g.getFontMetrics().stringWidth(relay) / 2, PANEL_HEIGHT - 108);
        RetroUI.drawHintBar(g, PANEL_WIDTH / 2, PANEL_HEIGHT - 48, "Esc to go back");
    }

    private void renderMultiplayerHost(Graphics2D g) {
        drawCenteredMenuBackdrop(g, "HOSTING");
        int panelW = 900, panelH = 330;
        int panelX = PANEL_WIDTH / 2 - panelW / 2, panelY = 240;
        RetroUI.drawPanel(g, panelX, panelY, panelW, panelH);
        g.setFont(RetroUI.FONT_BODY);
        NetworkClient.Status s = net.getStatus();
        int cy = panelY + 81;
        if (s == NetworkClient.Status.CONNECTING) {
            drawCentered(g, "Connecting to relay server...", RetroUI.FONT_BODY, cy, RetroUI.TEXT_NORMAL);
        } else if (s == NetworkClient.Status.WAITING_FOR_PEER) {
            drawCentered(g, "Your code:", RetroUI.pixel(22f), cy, RetroUI.TEXT_NORMAL);
            String code = net.getRoomCode() == null ? "-----" : net.getRoomCode();
            drawCentered(g, code, RetroUI.pixel(56f), cy + 96, RetroUI.TEXT_SELECTED);
            drawCentered(g, "Share this with your friend - waiting for them to join...", RetroUI.FONT_SMALL, cy + 156, RetroUI.TEXT_DIM);
        } else if (s == NetworkClient.Status.ERROR) {
            drawCentered(g, "Could not host: " + net.getLastError(), RetroUI.FONT_SMALL, cy, new Color(235, 80, 80));
        }
        drawCentered(g, "Esc to cancel", RetroUI.FONT_SMALL, panelY + panelH - 33, RetroUI.TEXT_DIM);
    }

    private void renderMultiplayerJoin(Graphics2D g) {
        drawCenteredMenuBackdrop(g, "JOIN GAME");
        int panelW = 900, panelH = 270;
        int panelX = PANEL_WIDTH / 2 - panelW / 2, panelY = 240;
        RetroUI.drawPanel(g, panelX, panelY, panelW, panelH);
        int cy = panelY + 81;
        if (enteringJoinCode) {
            drawCentered(g, "Enter code:", RetroUI.pixel(22f), cy, RetroUI.TEXT_NORMAL);
            drawCentered(g, joinCodeInput.toString() + "_", RetroUI.pixel(46f), cy + 87, RetroUI.TEXT_SELECTED);
        } else {
            NetworkClient.Status s = net.getStatus();
            if (s == NetworkClient.Status.CONNECTING) {
                drawCentered(g, "Connecting...", RetroUI.FONT_BODY, cy, RetroUI.TEXT_NORMAL);
            } else if (s == NetworkClient.Status.ERROR) {
                drawCentered(g, "Could not join: " + net.getLastError(), RetroUI.FONT_SMALL, cy, new Color(235, 80, 80));
                drawCentered(g, "Enter to try a different code", RetroUI.FONT_SMALL, cy + 48, RetroUI.TEXT_DIM);
            }
        }
        drawCentered(g, "Esc to cancel", RetroUI.FONT_SMALL, panelY + panelH - 33, RetroUI.TEXT_DIM);
    }

    private void drawCentered(Graphics2D g, String text, Font font, int baselineY, Color color) {
        g.setFont(font);
        RetroUI.drawShadowedText(g, text, PANEL_WIDTH / 2 - g.getFontMetrics().stringWidth(text) / 2, baselineY, color);
    }

    private void renderPlaying(Graphics2D g) {
        int shakeX = 0, shakeY = 0;
        if (shakeTimer > 0) {
            double falloff = Math.min(1, shakeTimer / 0.3);
            shakeX = (int) ((Math.random() - 0.5) * 2 * shakeMagnitude * falloff);
            shakeY = (int) ((Math.random() - 0.5) * 2 * shakeMagnitude * falloff);
        }
        g.translate(shakeX, shakeY);

        currentRoom.render(g);

        for (Pickup p : currentRoom.pickups) p.render(g);
        for (Chest c : currentRoom.chests) c.render(g);
        for (Bush b : currentRoom.bushes) if (b != carriedBush) b.render(g);

        List<Object> depthSorted = new ArrayList<>();
        depthSorted.addAll(currentRoom.enemies);
        depthSorted.add(player);
        depthSorted.sort((a, b) -> Double.compare(yOf(a), yOf(b)));
        for (Object o : depthSorted) {
            if (o instanceof Enemy) {
                Enemy e = (Enemy) o;
                if (e.alive) e.render(g);
            } else {
                player.render(g);
            }
        }
        // Drawn last so the lifted bush reads as held overhead, on top of
        // the player sprite, rather than sorted in with room decoration.
        if (carriedBush != null) carriedBush.render(g);

        if (multiplayer && remote.everReceived) {
            Player.drawAt(g, remote.x, remote.y, Config.PLAYER_SIZE, remote.facing, remote.anim, remote.animFrame);
        }

        for (Bomb b : bombs) b.render(g);
        for (Projectile p : projectiles) p.render(g);

        g.translate(-shakeX, -shakeY);
        renderHud(g);

        // popup toast: auto-sized centered chip instead of a full-width bar
        if (popupTimer > 0 && popupText != null) {
            g.setFont(RetroUI.pixel(16f));
            java.awt.FontMetrics fm = g.getFontMetrics();
            int tw = fm.stringWidth(popupText);
            int padX = 36, h = 66;
            int x = PANEL_WIDTH / 2 - tw / 2 - padX, y = PANEL_HEIGHT / 2 - h / 2;
            RetroUI.drawChip(g, x, y, tw + padX * 2, h);
            RetroUI.drawShadowedText(g, popupText, PANEL_WIDTH / 2 - tw / 2, PANEL_HEIGHT / 2 + fm.getAscent() / 2 - 2, RetroUI.TEXT_NORMAL);
        }
    }

    private double yOf(Object o) {
        return o instanceof Enemy ? ((Enemy) o).y : player.y;
    }

    /** Modern HUD: a soft top scrim for contrast, then floating glass chips -
     *  hearts in one card, each item (rupees/bombs/arrows) as its own chip,
     *  and a status chip pinned to the right edge. */
    private void renderHud(Graphics2D g) {
        g.setPaint(new GradientPaint(0, 0, new Color(8, 10, 20, 160), 0, Config.HUD_HEIGHT, new Color(8, 10, 20, 0)));
        g.fillRect(0, 0, PANEL_WIDTH, Config.HUD_HEIGHT);

        int chipY = 12, chipH = 54;

        BufferedImage heartsSheet = Assets.get("guihearts2.png");
        BufferedImage heartFull = Assets.crop(heartsSheet, 0, 0, 18, 16);
        BufferedImage heartEmpty = Assets.crop(heartsSheet, 18, 0, 18, 16);
        int heartsW = player.maxHealth * 36 + 24;
        int hx = 18;
        RetroUI.drawChip(g, hx, chipY, heartsW, chipH);
        for (int i = 0; i < player.maxHealth; i++) {
            BufferedImage h = i < player.health ? heartFull : heartEmpty;
            g.drawImage(h, hx + 15 + i * 36, chipY + 12, 33, 30, null);
        }

        int x = hx + heartsW + 15;
        BufferedImage rupeeIcon = Assets.get("rupeegui2.png");
        x = drawItemChip(g, x, chipY, chipH, rupeeIcon, player.rupees);
        BufferedImage bombIcon = Assets.crop(Assets.get("bombs.png"), 0, 0, 24, 40);
        x = drawItemChip(g, x, chipY, chipH, bombIcon, player.bombs);
        BufferedImage arrowIcon = Assets.crop(Assets.get("arrows.png"), 0, 0, 28, 28);
        x = drawItemChip(g, x, chipY, chipH, arrowIcon, player.arrows);

        // equipped weapon chip - not a count, just the icon + a Tab hint
        BufferedImage weaponIcon = Assets.get(player.weapon.sprite);
        int wChipW = 18 + 30 + 12 + 60 + 18;
        RetroUI.drawChip(g, x, chipY, wChipW, chipH);
        double ws = Math.min(30.0 / weaponIcon.getWidth(), (chipH - 10.0) / weaponIcon.getHeight());
        int wdw = (int) (weaponIcon.getWidth() * ws), wdh = (int) (weaponIcon.getHeight() * ws);
        g.drawImage(weaponIcon, x + 18 + (30 - wdw) / 2, chipY + (chipH - wdh) / 2, wdw, wdh, null);
        g.setFont(RetroUI.pixel(11f));
        g.setColor(RetroUI.TEXT_DIM);
        g.drawString("TAB", x + 18 + 30 + 12, chipY + chipH / 2 + 4);

        g.setFont(RetroUI.FONT_SMALL);
        java.awt.FontMetrics fm = g.getFontMetrics();
        String status;
        Color statusColor;
        if (multiplayer) {
            status = (isHost ? "HOST" : "GUEST") + " CO-OP  P2 " + remote.health + "/5";
            statusColor = remote.everReceived ? new Color(120, 220, 120) : Color.ORANGE;
        } else {
            status = "P PAUSE";
            statusColor = RetroUI.TEXT_DIM;
        }
        int sw = fm.stringWidth(status);
        int sx = PANEL_WIDTH - sw - 66;
        RetroUI.drawChip(g, sx, chipY, sw + 48, chipH);
        g.setColor(statusColor);
        g.drawString(status, sx + 24, chipY + chipH / 2 + fm.getAscent() / 2 - 2);
    }

    /** One icon + count chip; returns the x where the next chip starts. */
    private int drawItemChip(Graphics2D g, int x, int y, int h, BufferedImage icon, int count) {
        g.setFont(RetroUI.pixel(16f));
        java.awt.FontMetrics fm = g.getFontMetrics();
        String label = "x" + count;
        int iconW = 30;
        int w = 18 + iconW + 12 + fm.stringWidth(label) + 18;
        RetroUI.drawChip(g, x, y, w, h);
        // keep the icon's own aspect ratio inside a 30x36 slot
        double s = Math.min(iconW / (double) icon.getWidth(), (h - 18) / (double) icon.getHeight());
        int dw = (int) (icon.getWidth() * s), dh = (int) (icon.getHeight() * s);
        g.drawImage(icon, x + 18 + (iconW - dw) / 2, y + (h - dh) / 2, dw, dh, null);
        g.setColor(RetroUI.TEXT_NORMAL);
        g.drawString(label, x + 18 + iconW + 12, y + h / 2 + fm.getAscent() / 2 - 2);
        return x + w + 15;
    }

    private void renderPauseOverlay(Graphics2D g) {
        g.setColor(new Color(0, 0, 0, 150));
        g.fillRect(0, 0, PANEL_WIDTH, PANEL_HEIGHT);
        int panelW = 540, panelH = 210;
        int panelX = PANEL_WIDTH / 2 - panelW / 2, panelY = PANEL_HEIGHT / 2 - panelH / 2;
        RetroUI.drawPanel(g, panelX, panelY, panelW, panelH);
        drawCentered(g, "PAUSED", RetroUI.FONT_HEADING, panelY + 96, RetroUI.TEXT_SELECTED);
        drawCentered(g, "Press P to resume", RetroUI.FONT_BODY, panelY + 153, RetroUI.TEXT_NORMAL);
    }

    /** Inventory (Tab): weapon cards with the equipped one badged, plus a
     *  supplies row - drawn over the dimmed live scene like the pause menu. */
    private void renderInventoryOverlay(Graphics2D g) {
        g.setColor(new Color(0, 0, 0, 165));
        g.fillRect(0, 0, PANEL_WIDTH, PANEL_HEIGHT);

        Weapon[] all = Weapon.values();
        int cardW = 240, cardH = 280, cardGap = 30;
        int panelW = all.length * cardW + (all.length - 1) * cardGap + 120;
        int panelH = 560;
        int panelX = PANEL_WIDTH / 2 - panelW / 2, panelY = PANEL_HEIGHT / 2 - panelH / 2;
        RetroUI.drawPanel(g, panelX, panelY, panelW, panelH);

        drawCentered(g, "INVENTORY", RetroUI.FONT_HEADING, panelY + 66, RetroUI.TEXT_SELECTED);

        int cardsX = PANEL_WIDTH / 2 - (all.length * cardW + (all.length - 1) * cardGap) / 2;
        int cardY = panelY + 105;
        g.setFont(RetroUI.FONT_SMALL);
        java.awt.FontMetrics fm = g.getFontMetrics();
        for (int i = 0; i < all.length; i++) {
            Weapon w = all[i];
            int cx = cardsX + i * (cardW + cardGap);
            boolean owned = player.ownedWeapons.contains(w);
            boolean equipped = player.weapon == w;
            boolean selected = invIndex == i;

            g.setColor(new Color(10, 12, 26, 210));
            g.fillRoundRect(cx, cardY, cardW, cardH, 18, 18);
            g.setColor(selected ? RetroUI.ACCENT : new Color(255, 255, 255, 40));
            g.setStroke(new java.awt.BasicStroke(selected ? 3f : 1.4f));
            g.drawRoundRect(cx, cardY, cardW, cardH, 18, 18);
            g.setStroke(new java.awt.BasicStroke(1f));

            if (owned) {
                BufferedImage icon = Assets.get(w.sprite);
                double s = Math.min(120.0 / icon.getWidth(), 160.0 / icon.getHeight());
                int dw = (int) (icon.getWidth() * s), dh = (int) (icon.getHeight() * s);
                g.drawImage(icon, cx + cardW / 2 - dw / 2, cardY + 105 - dh / 2, dw, dh, null);
                g.setFont(RetroUI.FONT_SMALL);
                g.setColor(selected ? RetroUI.TEXT_SELECTED : RetroUI.TEXT_NORMAL);
                g.drawString(w.label, cx + cardW / 2 - fm.stringWidth(w.label) / 2, cardY + 215);
                g.setFont(RetroUI.pixel(11f));
                String stats = "DMG " + w.damage + "  RCH " + w.reach;
                g.setColor(RetroUI.TEXT_DIM);
                g.drawString(stats, cx + cardW / 2 - g.getFontMetrics().stringWidth(stats) / 2, cardY + 240);
                if (equipped) {
                    g.setFont(RetroUI.pixel(11f));
                    String tag = "EQUIPPED";
                    int tw = g.getFontMetrics().stringWidth(tag);
                    g.setColor(RetroUI.ACCENT);
                    g.fillRoundRect(cx + cardW / 2 - tw / 2 - 12, cardY + 252, tw + 24, 22, 22, 22);
                    g.setColor(new Color(24, 18, 4));
                    g.drawString(tag, cx + cardW / 2 - tw / 2, cardY + 268);
                }
            } else {
                g.setFont(RetroUI.pixel(30f));
                g.setColor(new Color(255, 255, 255, 60));
                g.drawString("?", cx + cardW / 2 - 15, cardY + 120);
                g.setFont(RetroUI.FONT_SMALL);
                g.setColor(RetroUI.TEXT_DIM);
                String hint = "Find in chests";
                g.drawString(hint, cx + cardW / 2 - fm.stringWidth(hint) / 2, cardY + 215);
            }
        }

        // supplies row
        int chipY = panelY + panelH - 130, chipH = 54;
        int sx = PANEL_WIDTH / 2 - 280;
        sx = drawItemChip(g, sx, chipY, chipH, Assets.get("rupeegui2.png"), player.rupees);
        sx = drawItemChip(g, sx, chipY, chipH, Assets.crop(Assets.get("bombs.png"), 0, 0, 24, 40), player.bombs);
        sx = drawItemChip(g, sx, chipY, chipH, Assets.crop(Assets.get("arrows.png"), 0, 0, 28, 28), player.arrows);
        BufferedImage heart = Assets.crop(Assets.get("guihearts2.png"), 0, 0, 18, 16);
        drawItemChip(g, sx, chipY, chipH, heart, player.health);

        RetroUI.drawHintBar(g, PANEL_WIDTH / 2, panelY + panelH - 36, "A/D select - Enter equip - Tab close");
    }

    private void renderGameOver(Graphics2D g) {
        g.setColor(Color.BLACK);
        g.fillRect(0, 0, PANEL_WIDTH, PANEL_HEIGHT);
        int panelW = 900, panelH = 240;
        int panelX = PANEL_WIDTH / 2 - panelW / 2, panelY = PANEL_HEIGHT / 2 - panelH / 2;
        RetroUI.drawPanel(g, panelX, panelY, panelW, panelH);
        drawCentered(g, "GAME OVER", RetroUI.FONT_HEADING, panelY + 111, new Color(220, 60, 60));
        drawCentered(g, "Press Enter to return to the title screen", RetroUI.FONT_BODY, panelY + 174, RetroUI.TEXT_NORMAL);
    }

    private void renderWin(Graphics2D g) {
        g.drawImage(Assets.get("castle.png"), 0, 0, PANEL_WIDTH, PANEL_HEIGHT, null);
        g.setColor(new Color(0, 0, 0, 140));
        g.fillRect(0, 0, PANEL_WIDTH, PANEL_HEIGHT);

        RetroUI.drawTriforce(g, PANEL_WIDTH / 2, 90, 96);

        g.setFont(RetroUI.pixel(64f));
        String victory = "VICTORY!";
        int vw = g.getFontMetrics().stringWidth(victory);
        g.setColor(new Color(120, 20, 20));
        g.drawString(victory, PANEL_WIDTH / 2 - vw / 2 + 4, 319);
        g.setColor(new Color(230, 190, 90));
        g.drawString(victory, PANEL_WIDTH / 2 - vw / 2, 315);

        int panelW = 960, panelH = 150, panelY = 375;
        RetroUI.drawPanel(g, PANEL_WIDTH / 2 - panelW / 2, panelY, panelW, panelH);
        drawCentered(g, "You conquered all four guardians!", RetroUI.pixel(24f), panelY + 66, RetroUI.TEXT_SELECTED);
        drawCentered(g, "Press Enter to return to the title screen", RetroUI.FONT_SMALL, panelY + 111, RetroUI.TEXT_NORMAL);
    }
}
