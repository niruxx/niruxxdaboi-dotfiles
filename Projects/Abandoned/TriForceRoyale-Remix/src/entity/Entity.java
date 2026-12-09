package entity;

import java.awt.Rectangle;

public abstract class Entity {
    public double x, y;
    public int width, height;
    public boolean alive = true;

    public Rectangle bounds() {
        return new Rectangle((int) x, (int) y, width, height);
    }

    public double centerX() { return x + width / 2.0; }
    public double centerY() { return y + height / 2.0; }
}
