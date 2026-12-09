package entity;

import game.Assets;

import java.awt.Graphics2D;
import java.awt.image.BufferedImage;

public class Pickup extends Entity {
    public enum Type { RUPEE, HEART, BOMB_AMMO, ARROW_AMMO, FAIRY }

    private static final BufferedImage RUPEE_SHEET = Assets.get("rupee.png");
    private static final BufferedImage[] RUPEE_FRAMES = {
            Assets.crop(RUPEE_SHEET, 0, 0, 34, 22),
            Assets.crop(RUPEE_SHEET, 34, 0, 34, 22),
            Assets.crop(RUPEE_SHEET, 68, 0, 34, 22)
    };
    private static final BufferedImage HEART_IMG = Assets.get("heart1.png");
    private static final BufferedImage BOMB_ICON = Assets.crop(Assets.get("bombs.png"), 0, 0, 24, 40);
    private static final BufferedImage ARROW_ICON = Assets.crop(Assets.get("arrows.png"), 0, 0, 28, 28);
    private static final BufferedImage[] FAIRY_FRAMES = {
            Assets.crop(Assets.get("fairy.png"), 0, 0, 22, 22),
            Assets.crop(Assets.get("fairy.png"), 26, 0, 22, 22)
    };

    public final Type type;
    public boolean collected = false;
    private double animTimer = 0;
    private int frame = 0;
    private double bobPhase;

    public Pickup(Type type, double x, double y, int size) {
        this.type = type;
        this.x = x;
        this.y = y;
        this.width = size;
        this.height = size;
        this.bobPhase = Math.random() * Math.PI * 2;
    }

    public void update(double dt) {
        animTimer += dt;
        bobPhase += dt * 4;
        if (animTimer > 0.15) {
            animTimer = 0;
            frame = (frame + 1) % 3;
        }
    }

    public void render(Graphics2D g) {
        if (collected) return;
        int bob = (int) (Math.sin(bobPhase) * 3);
        BufferedImage img;
        switch (type) {
            case RUPEE: img = RUPEE_FRAMES[frame]; break;
            case HEART: img = HEART_IMG; break;
            case BOMB_AMMO: img = BOMB_ICON; break;
            case ARROW_AMMO: img = ARROW_ICON; break;
            default: img = FAIRY_FRAMES[frame % 2]; break;
        }
        g.drawImage(img, (int) x, (int) y + bob, width, height, null);
    }
}
