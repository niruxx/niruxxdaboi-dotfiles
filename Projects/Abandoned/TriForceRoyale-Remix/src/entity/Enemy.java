package entity;

import game.Assets;

import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.Rectangle;
import java.awt.image.BufferedImage;

public class Enemy extends Entity {
    public enum EnemyType { SOLDIER_BLUE, SOLDIER_WHITE, ARMOS, BOSS }
    private enum State { IDLE, CHASE }

    private static final double INVULN_TIME = 0.35;
    private static final double KNOCKBACK_SPEED = 390;
    private static final double KNOCKBACK_DECAY = 1350;

    // Set once from the Difficulty setting (game.GamePanel) before a room's
    // enemies are constructed; scales every enemy's hp and contact damage.
    public static double hpScale = 1.0;
    public static double damageScale = 1.0;

    // Soldier / boss sheets: 20px grid. row0=idle stance, row1=attack stance (3 frames each).
    private static final int CELL = 32;
    private static final BufferedImage BLUE_SHEET = Assets.get("blue-soldier.png");
    private static final BufferedImage WHITE_SHEET = Assets.get("white-soldier.png");
    private static final BufferedImage BOSS_SHEET = Assets.get("boss.png");
    private static final BufferedImage ARMOS_SHEET = Assets.get("armos.png");
    private static final BufferedImage ARMOS_IDLE = Assets.crop(ARMOS_SHEET, 0, 0, 28, 34);
    private static final BufferedImage ARMOS_AWAKE = Assets.crop(ARMOS_SHEET, 28, 0, 28, 34);

    public final EnemyType type;
    public int hp;
    public final int maxHp;
    public final int contactDamage;
    private final double speed;
    private final double aggroRadius;
    public boolean dormant;
    public boolean deathHandled = false;

    private State state = State.IDLE;
    private double hurtTimer = 0;
    private double knockVX = 0, knockVY = 0;
    private double wanderTimer = 0;
    private double wanderDx = 0, wanderDy = 0;
    private double animTimer = 0;
    private int animFrame = 0;

    public Enemy(EnemyType type, double x, double y, int size) {
        this(type, x, y, size, 1.0, 1.0);
    }

    /** hpMult/dmgMult scale a single enemy beyond the global difficulty
     *  scale - used for boss-gauntlet rooms where later fights hit harder
     *  than the global Difficulty setting alone would make them. */
    public Enemy(EnemyType type, double x, double y, int size, double hpMult, double dmgMult) {
        this.type = type;
        this.x = x;
        this.y = y;
        this.width = size;
        this.height = size;
        int baseHp, baseDamage;
        switch (type) {
            case SOLDIER_BLUE: baseHp = 3; baseDamage = 1; speed = 105; aggroRadius = 210; break;
            case SOLDIER_WHITE: baseHp = 4; baseDamage = 1; speed = 123; aggroRadius = 225; break;
            case ARMOS: baseHp = 5; baseDamage = 1; speed = 158; aggroRadius = 145; dormant = true; break;
            default: baseHp = 10; baseDamage = 2; speed = 83; aggroRadius = 360; break;
        }
        hp = Math.max(1, (int) Math.round(baseHp * hpScale * hpMult));
        contactDamage = Math.max(1, (int) Math.round(baseDamage * damageScale * dmgMult));
        maxHp = hp;
    }

    public void update(double dt, double playerCx, double playerCy, Rectangle roomBounds) {
        if (!alive) return;
        if (hurtTimer > 0) hurtTimer -= dt;

        double dx = playerCx - centerX();
        double dy = playerCy - centerY();
        double dist = Math.hypot(dx, dy);

        if (type == EnemyType.ARMOS && dormant) {
            if (dist < aggroRadius) dormant = false;
        } else {
            boolean chasing = dist < aggroRadius;
            state = chasing ? State.CHASE : State.IDLE;
            double mvx, mvy;
            if (chasing && dist > width * 0.35) {
                // stop pressing in once adjacent so they don't jitter against the player
                mvx = dx / dist;
                mvy = dy / dist;
            } else if (chasing) {
                mvx = 0;
                mvy = 0;
            } else {
                // ALttP-style patrol: amble in a direction for a while, then
                // pause and look around before picking a new one
                wanderTimer -= dt;
                if (wanderTimer <= 0) {
                    if (Math.random() < 0.35) {
                        wanderTimer = 0.6 + Math.random() * 1.0; // idle pause
                        wanderDx = 0;
                        wanderDy = 0;
                    } else {
                        wanderTimer = 1 + Math.random() * 1.5;
                        double a = Math.random() * Math.PI * 2;
                        wanderDx = Math.cos(a);
                        wanderDy = Math.sin(a);
                    }
                }
                mvx = wanderDx;
                mvy = wanderDy;
            }
            double mult = chasing ? 1.0 : 0.35;
            x += mvx * speed * mult * dt;
            y += mvy * speed * mult * dt;
        }

        // knockback impulse decays over time and overrides normal movement
        if (Math.abs(knockVX) > 1 || Math.abs(knockVY) > 1) {
            x += knockVX * dt;
            y += knockVY * dt;
            knockVX -= Math.signum(knockVX) * Math.min(Math.abs(knockVX), KNOCKBACK_DECAY * dt);
            knockVY -= Math.signum(knockVY) * Math.min(Math.abs(knockVY), KNOCKBACK_DECAY * dt);
        }

        x = Math.max(roomBounds.x, Math.min(x, roomBounds.x + roomBounds.width - width));
        y = Math.max(roomBounds.y, Math.min(y, roomBounds.y + roomBounds.height - height));

        animTimer += dt;
        if (animTimer > 0.18) {
            animTimer = 0;
            animFrame = (animFrame + 1) % 3;
        }
    }

    public boolean isThreat() {
        return alive && !(type == EnemyType.ARMOS && dormant);
    }

    public void takeDamage(int dmg, double fromX, double fromY) {
        if (!alive || hurtTimer > 0) return;
        hp -= dmg;
        hurtTimer = INVULN_TIME;
        double dx = centerX() - fromX;
        double dy = centerY() - fromY;
        double d = Math.hypot(dx, dy);
        if (d < 0.01) { dx = 1; dy = 0; d = 1; }
        knockVX = dx / d * KNOCKBACK_SPEED;
        knockVY = dy / d * KNOCKBACK_SPEED;
        if (type == EnemyType.ARMOS) dormant = false;
        if (hp <= 0) alive = false;
    }

    public void render(Graphics2D g) {
        BufferedImage img;
        if (type == EnemyType.ARMOS) {
            img = dormant ? ARMOS_IDLE : ARMOS_AWAKE;
        } else {
            BufferedImage sheet = type == EnemyType.SOLDIER_BLUE ? BLUE_SHEET
                    : type == EnemyType.SOLDIER_WHITE ? WHITE_SHEET : BOSS_SHEET;
            int row = state == State.CHASE ? 1 : 0;
            img = Assets.crop(sheet, animFrame * CELL, row * CELL, CELL, CELL);
        }
        // drop shadow (ALttP grounds every sprite this way)
        g.setColor(new Color(0, 0, 0, 70));
        g.fillOval((int) (x + width * 0.14), (int) (y + height * 0.84), (int) (width * 0.72), (int) (height * 0.20));

        boolean flicker = hurtTimer > 0 && ((int) (hurtTimer * 20)) % 2 == 0;
        if (flicker) {
            g.setComposite(java.awt.AlphaComposite.getInstance(java.awt.AlphaComposite.SRC_OVER, 0.4f));
        }
        g.drawImage(img, (int) x, (int) y, width, height, null);
        if (flicker) {
            g.setComposite(java.awt.AlphaComposite.getInstance(java.awt.AlphaComposite.SRC_OVER, 1f));
        }
        // health bar for tougher enemies
        if (maxHp > 4 && hp < maxHp && hp > 0) {
            g.setColor(Color.BLACK);
            g.fillRect((int) x, (int) y - 12, width, 7);
            g.setColor(Color.RED);
            g.fillRect((int) x, (int) y - 12, (int) (width * (hp / (double) maxHp)), 7);
        }
    }
}
