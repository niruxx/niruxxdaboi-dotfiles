package entity;

import game.Assets;
import world.Direction;

import java.awt.Graphics2D;
import java.awt.geom.AffineTransform;
import java.awt.image.BufferedImage;

/** An arrow fired by the player. The sheet only contains an up-pointing
 *  arrow, so other directions are produced by rotating it in render(). */
public class Projectile extends Entity {
    private static final BufferedImage SPRITE = Assets.crop(Assets.get("arrows.png"), 0, 0, 28, 28);
    private static final double SPEED = 630; // px/sec

    public final Direction direction;
    public final int damage = 2;

    public Projectile(double x, double y, Direction direction, int size) {
        this.x = x;
        this.y = y;
        this.direction = direction;
        this.width = size;
        this.height = size;
    }

    public void update(double dt) {
        x += direction.dx * SPEED * dt;
        y += direction.dy * SPEED * dt;
    }

    public void render(Graphics2D g) {
        double rotation;
        switch (direction) {
            case RIGHT: rotation = Math.PI / 2; break;
            case DOWN: rotation = Math.PI; break;
            case LEFT: rotation = -Math.PI / 2; break;
            default: rotation = 0; break;
        }
        AffineTransform old = g.getTransform();
        g.translate(x + width / 2.0, y + height / 2.0);
        g.rotate(rotation);
        g.drawImage(SPRITE, -width / 2, -height / 2, width, height, null);
        g.setTransform(old);
    }
}
