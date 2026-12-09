package game;

/** Logical render resolution and entity sizes. The game world is a 32x18
 *  grid of 60px tiles = a native 1920x1080 canvas, letterbox-scaled to
 *  whatever size the window actually is. */
public class Config {
    public static final int GAME_WIDTH = 1920;
    public static final int GAME_HEIGHT = 1080;
    public static final int HUD_HEIGHT = 84;
    public static final int PLAYER_SIZE = 78;
    public static final int ENEMY_SIZE = 88;
    public static final int BOSS_SIZE = 144;
    public static final int ARMOS_SIZE = 100;
    public static final int PICKUP_SIZE = 45;
    public static final int PROJECTILE_SIZE = 39;
    public static final int BOMB_SIZE = 42;
}
