package entity;

import game.Assets;

import java.awt.Graphics2D;
import java.awt.image.BufferedImage;

/** A cuttable decoration (src/images/items.png). Blocks movement until the
 *  player swings a sword through it, then it disappears. Can also be lifted
 *  (grab hotkey) and thrown at an enemy or wall, ALttP-style. */
public class Bush extends Entity {
    private static final BufferedImage SHEET = Assets.get("items.png");
    private static final BufferedImage FRAME = Assets.crop(SHEET, 0, 0, 16, 16);
    private static final BufferedImage CUT_FRAME = Assets.crop(SHEET, 17, 0, 16, 16);
    private static final double THROWN_LIFETIME = 0.7;

    private double cutFlashTimer = 0;
    public boolean carried = false;
    public boolean thrown = false;
    private double vx, vy;
    private double thrownTimer = 0;

    public Bush(double x, double y, int size) {
        this.x = x;
        this.y = y;
        this.width = size;
        this.height = size;
    }

    public void cut() {
        alive = false;
    }

    /** Grabbed: taken out of play at its spot, to be repositioned over the
     *  player's head each frame by GamePanel while carried. */
    public void grab() {
        carried = true;
    }

    public void throwFrom(double startX, double startY, double dirX, double dirY, double speed) {
        x = startX;
        y = startY;
        vx = dirX * speed;
        vy = dirY * speed;
        carried = false;
        thrown = true;
        thrownTimer = 0;
    }

    public void update(double dt) {
        if (cutFlashTimer > 0) cutFlashTimer -= dt;
        if (thrown) {
            x += vx * dt;
            y += vy * dt;
            thrownTimer += dt;
            if (thrownTimer > THROWN_LIFETIME) {
                thrown = false;
                alive = false;
            }
        }
    }

    public void render(Graphics2D g) {
        if (!alive) return;
        BufferedImage img = cutFlashTimer > 0 ? CUT_FRAME : FRAME;
        g.drawImage(img, (int) x, (int) y, width, height, null);
    }
}
