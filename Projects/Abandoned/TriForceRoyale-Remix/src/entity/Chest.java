package entity;

import game.Assets;

import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.image.BufferedImage;

/** A treasure chest (src/images/chest.png: closed at x0, open at x17).
 *  Solid; opened with the grab key when the player stands beside it, rolling
 *  a random reward - see GamePanel.tryOpenChest(). */
public class Chest extends Entity {
    private static final BufferedImage SHEET = Assets.get("chest.png");
    private static final BufferedImage CLOSED = Assets.crop(SHEET, 0, 0, 16, 16);
    private static final BufferedImage OPEN = Assets.crop(SHEET, 17, 0, 16, 16);

    public boolean opened = false;

    public Chest(double x, double y, int size) {
        this.x = x;
        this.y = y;
        this.width = size;
        this.height = size;
    }

    public void render(Graphics2D g) {
        g.setColor(new Color(0, 0, 0, 70));
        g.fillOval((int) (x + width * 0.1), (int) (y + height * 0.82), (int) (width * 0.8), (int) (height * 0.2));
        g.drawImage(opened ? OPEN : CLOSED, (int) x, (int) y, width, height, null);
    }
}
