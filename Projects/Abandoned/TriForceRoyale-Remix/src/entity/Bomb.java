package entity;

import game.Assets;

import java.awt.Graphics2D;
import java.awt.image.BufferedImage;

public class Bomb extends Entity {
    private static final BufferedImage SHEET = Assets.get("bombs.png");
    private static final BufferedImage BOMB_IMG = Assets.crop(SHEET, 0, 0, 24, 40);
    private static final BufferedImage[] EXPLOSION_FRAMES = {
            Assets.crop(SHEET, 24, 0, 34, 40),
            Assets.crop(SHEET, 58, 0, 48, 40)
    };

    public static final double FUSE_TIME = 1.5;
    public static final double EXPLOSION_TIME = 0.4;
    public static final double EXPLOSION_RADIUS = 105;
    public final int damage = 3;

    private double timer = 0;
    public boolean exploded = false;
    public boolean dealtDamage = false;

    public Bomb(double x, double y, int size) {
        this.x = x;
        this.y = y;
        this.width = size;
        this.height = size;
    }

    public void update(double dt) {
        timer += dt;
        if (!exploded && timer >= FUSE_TIME) {
            exploded = true;
            timer = 0;
        } else if (exploded && timer >= EXPLOSION_TIME) {
            alive = false;
        }
    }

    public void render(Graphics2D g) {
        if (!exploded) {
            boolean flash = ((int) (timer * 8)) % 2 == 0;
            g.drawImage(BOMB_IMG, (int) x, (int) y, width, height, null);
            if (flash) {
                g.setColor(new java.awt.Color(255, 80, 80, 120));
                g.fillOval((int) x, (int) y, width, height);
            }
        } else {
            int r = (int) (EXPLOSION_RADIUS * 2);
            int frame = ((int) (timer * 20)) % 2;
            g.drawImage(EXPLOSION_FRAMES[frame], (int) (centerX() - r / 2.0), (int) (centerY() - r / 2.0), r, r, null);
        }
    }
}
