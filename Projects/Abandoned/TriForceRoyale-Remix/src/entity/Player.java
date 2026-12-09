package entity;

import game.Assets;
import game.KeyHandler;
import world.Direction;

import java.awt.Graphics2D;
import java.awt.Rectangle;
import java.awt.image.BufferedImage;

public class Player extends Entity {
    public enum Anim { WALK, ATTACK, GRAB, DEAD }

    // Hand-authored original sheet (player.png): a simple 4-col x 7-row grid of
    // 20x24 cells, transparent background, no RPG-Maker-style normalization
    // needed since every frame is already the same size. Rows 0-2 are the
    // down/up/right walk cycles ([stand, stepA, stand, stepB]); rows 3-5 are
    // the matching attack swings (3 frames each); row 6 is the death sequence.
    // LEFT reuses the RIGHT frames mirrored at draw time - see drawAt().
    private static final BufferedImage SHEET = Assets.get("player.png");
    private static final int CELL_W = 32;
    private static final int CELL_H = 40;

    private static final int[][] DOWN_WALK  = row(0, 4);
    private static final int[][] UP_WALK    = row(1, 4);
    private static final int[][] RIGHT_WALK = row(2, 4);
    private static final int[][] DOWN_ATTACK  = row(3, 3);
    private static final int[][] UP_ATTACK    = row(4, 3);
    private static final int[][] RIGHT_ATTACK = row(5, 3);
    private static final int[][] DEATH_FRAMES = row(6, 4);

    private static int[][] row(int rowIndex, int count) {
        int[][] frames = new int[count][];
        for (int col = 0; col < count; col++) {
            frames[col] = new int[]{col * CELL_W, rowIndex * CELL_H, CELL_W, CELL_H};
        }
        return frames;
    }

    public static final double SPEED = 330; // px/sec (~5.5 tiles/sec on 60px tiles; ALttP pace +10%)
    public static final double SPRINT_MULT = 1.45; // hold Shift
    // Velocity eases toward the target speed instead of snapping, so starts
    // and stops (and direction changes) feel smooth rather than instant.
    private static final double ACCEL = 2400; // px/sec^2
    public static final double GRAB_DURATION = 0.3;
    public static final double INVULN_TIME = 1.1;
    private static final double KNOCKBACK_SPEED = 360;
    private static final double KNOCKBACK_DECAY = 1050;

    public int maxHealth = 5;
    public int health = 5;
    public int rupees = 0;
    public int bombs = 5;
    public int arrows = 10;

    // Equipped weapon drives swing damage/reach/timing; more are found in
    // chests and swapped from the inventory screen (Tab).
    public Weapon weapon = Weapon.SWORD;
    public final java.util.List<Weapon> ownedWeapons = new java.util.ArrayList<>(java.util.List.of(Weapon.SWORD));

    public Direction facing = Direction.DOWN;
    public Anim anim = Anim.WALK;
    private double animTimer = 0;
    private int animFrame = 0;
    private double attackTimer = 0;
    private double attackCooldown = 0;
    private double grabTimer = 0;
    // Set by GamePanel while a liftable object (e.g. a bush) is held overhead;
    // blocks sword/bomb/arrow use until it's thrown, ALttP-style.
    public boolean carrying = false;
    private double invulnTimer = 0;
    private double deathTimer = 0;
    public boolean deathAnimDone = false;
    private double knockVX = 0, knockVY = 0;
    private double velX = 0, velY = 0;
    private boolean moving = false;

    public Player(double x, double y, int size) {
        this.x = x;
        this.y = y;
        this.width = size;
        this.height = size;
    }

    public boolean isAttacking() { return anim == Anim.ATTACK; }
    public boolean isDead() { return anim == Anim.DEAD; }
    public boolean isInvulnerable() { return invulnTimer > 0; }

    public boolean tryStartAttack() {
        if (anim == Anim.DEAD || anim == Anim.ATTACK || anim == Anim.GRAB || attackCooldown > 0 || carrying) return false;
        anim = Anim.ATTACK;
        attackTimer = weapon.duration;
        attackCooldown = weapon.cooldown;
        animFrame = 0;
        animTimer = 0;
        return true;
    }

    /** Brief overhead-lift pose played the instant a bush is grabbed; GamePanel
     *  owns the actual carried object and flips carrying on/off around it. */
    public boolean tryStartGrabAnim() {
        if (anim == Anim.DEAD || anim == Anim.ATTACK || anim == Anim.GRAB) return false;
        anim = Anim.GRAB;
        grabTimer = GRAB_DURATION;
        animFrame = 0;
        animTimer = 0;
        return true;
    }

    /** Active for the whole swing; enemies have their own hurt-invulnerability
     *  window so this can't hit the same enemy twice in one swing. */
    public Rectangle getAttackHitbox() {
        if (anim != Anim.ATTACK) return null;
        int reach = weapon.reach;
        switch (facing) {
            case UP: return new Rectangle((int) x, (int) (y - reach), width, reach + 15);
            case DOWN: return new Rectangle((int) x, (int) (y + height - 15), width, reach + 15);
            case LEFT: return new Rectangle((int) (x - reach), (int) y, reach + 15, height);
            default: return new Rectangle((int) (x + width - 15), (int) y, reach + 15, height);
        }
    }

    public void takeDamage(int dmg, double fromX, double fromY) {
        if (anim == Anim.DEAD || invulnTimer > 0) return;
        health -= dmg;
        invulnTimer = INVULN_TIME;
        double dx = centerX() - fromX;
        double dy = centerY() - fromY;
        double d = Math.hypot(dx, dy);
        if (d < 0.01) { dx = 0; dy = 1; d = 1; }
        knockVX = dx / d * KNOCKBACK_SPEED;
        knockVY = dy / d * KNOCKBACK_SPEED;
        if (health <= 0) {
            health = 0;
            anim = Anim.DEAD;
            deathTimer = 0;
            animFrame = 0;
            animTimer = 0;
        }
    }

    public void heal(int amount) {
        health = Math.min(maxHealth, health + amount);
    }

    public void update(double dt, KeyHandler kh, Rectangle roomBounds) {
        if (invulnTimer > 0) invulnTimer -= dt;
        if (attackCooldown > 0) attackCooldown -= dt;

        if (anim == Anim.DEAD) {
            deathTimer += dt;
            animTimer += dt;
            if (animTimer > 0.22 && animFrame < DEATH_FRAMES.length - 1) {
                animTimer = 0;
                animFrame++;
            }
            if (animFrame >= DEATH_FRAMES.length - 1 && deathTimer > 1.4) deathAnimDone = true;
            return;
        }

        if (anim == Anim.ATTACK) {
            attackTimer -= dt;
            if (attackTimer <= 0) anim = Anim.WALK;
        }
        if (anim == Anim.GRAB) {
            grabTimer -= dt;
            if (grabTimer <= 0) anim = Anim.WALK;
        }

        double mvx = 0, mvy = 0;
        if (anim != Anim.ATTACK && anim != Anim.GRAB) {
            if (kh.up()) mvy -= 1;
            if (kh.down()) mvy += 1;
            if (kh.left()) mvx -= 1;
            if (kh.right()) mvx += 1;
            // ALttP-style facing: while the currently-faced direction is still
            // held, adding a second (diagonal) direction strafes without
            // turning; only turn when the faced key is released or a fresh
            // direction is pressed on its own.
            boolean facingHeld =
                    (facing == Direction.UP && mvy < 0) || (facing == Direction.DOWN && mvy > 0)
                 || (facing == Direction.LEFT && mvx < 0) || (facing == Direction.RIGHT && mvx > 0);
            if ((mvx != 0 || mvy != 0) && !facingHeld) {
                if (mvy < 0) facing = Direction.UP;
                else if (mvy > 0) facing = Direction.DOWN;
                if (mvx < 0) facing = Direction.LEFT;
                else if (mvx > 0) facing = Direction.RIGHT;
            }
        }
        moving = mvx != 0 || mvy != 0;
        boolean sprinting = moving && kh.sprintHeld();
        double targetVX = 0, targetVY = 0;
        if (moving) {
            double len = Math.hypot(mvx, mvy);
            double speed = SPEED * (sprinting ? SPRINT_MULT : 1.0);
            targetVX = mvx / len * speed;
            targetVY = mvy / len * speed;
        }
        double maxStep = ACCEL * dt;
        velX += Math.max(-maxStep, Math.min(maxStep, targetVX - velX));
        velY += Math.max(-maxStep, Math.min(maxStep, targetVY - velY));
        x += velX * dt;
        y += velY * dt;

        if (Math.abs(knockVX) > 1 || Math.abs(knockVY) > 1) {
            x += knockVX * dt;
            y += knockVY * dt;
            knockVX -= Math.signum(knockVX) * Math.min(Math.abs(knockVX), KNOCKBACK_DECAY * dt);
            knockVY -= Math.signum(knockVY) * Math.min(Math.abs(knockVY), KNOCKBACK_DECAY * dt);
        }

        x = Math.max(roomBounds.x, Math.min(x, roomBounds.x + roomBounds.width - width));
        y = Math.max(roomBounds.y, Math.min(y, roomBounds.y + roomBounds.height - height));

        animTimer += dt;
        double frameRate = anim == Anim.ATTACK ? 0.09 : (sprinting ? 0.095 : 0.13);
        if (animTimer > frameRate) {
            animTimer = 0;
            int frameCount = anim == Anim.ATTACK ? attackFrameCount() : 4;
            animFrame = (animFrame + 1) % frameCount;
        }
        if (!moving && anim == Anim.WALK) animFrame = 0;
    }

    private int attackFrameCount() { return DOWN_ATTACK.length; }

    public int getAnimFrame() { return animFrame; }

    /** Toggled from the Video settings (Damage Flash); when off the player
     *  stays solid while invulnerable instead of blinking. */
    public static boolean flashOnHit = true;

    public void render(Graphics2D g) {
        boolean flicker = flashOnHit && invulnTimer > 0 && anim != Anim.DEAD && ((int) (invulnTimer * 16)) % 2 == 0;
        if (flicker) return; // skip draw this tick for a hit-flash flicker
        drawAt(g, x, y, width, facing, anim, animFrame, weapon);
    }

    /** Remote peers don't broadcast their weapon, so they render with the sword. */
    public static void drawAt(Graphics2D g, double x, double y, int size, Direction facing, Anim anim, int animFrame) {
        drawAt(g, x, y, size, facing, anim, animFrame, Weapon.SWORD);
    }

    /** Stateless draw used both for the local player and for rendering a
     *  multiplayer peer from their last-received network snapshot. The sheet
     *  only has down/up/right poses; LEFT is the RIGHT frame mirrored. */
    public static void drawAt(Graphics2D g, double x, double y, int size, Direction facing, Anim anim, int animFrame, Weapon weapon) {
        int[] frame;
        boolean mirror = facing == Direction.LEFT;
        Direction drawFacing = mirror ? Direction.RIGHT : facing;
        if (anim == Anim.DEAD) {
            frame = DEATH_FRAMES[Math.min(Math.max(animFrame, 0), DEATH_FRAMES.length - 1)];
        } else if (anim == Anim.ATTACK) {
            switch (drawFacing) {
                case UP: frame = UP_ATTACK[Math.floorMod(animFrame, UP_ATTACK.length)]; break;
                case DOWN: frame = DOWN_ATTACK[Math.floorMod(animFrame, DOWN_ATTACK.length)]; break;
                default: frame = RIGHT_ATTACK[Math.floorMod(animFrame, RIGHT_ATTACK.length)]; break;
            }
        } else if (anim == Anim.GRAB) {
            // No dedicated lift sprite exists yet; the attack windup pose
            // (arms raised) reads as "hoisting something overhead" held still.
            switch (drawFacing) {
                case UP: frame = UP_ATTACK[0]; break;
                case DOWN: frame = DOWN_ATTACK[0]; break;
                default: frame = RIGHT_ATTACK[0]; break;
            }
        } else {
            int idx = Math.floorMod(animFrame, 4);
            switch (drawFacing) {
                case UP: frame = UP_WALK[idx]; break;
                case DOWN: frame = DOWN_WALK[idx]; break;
                default: frame = RIGHT_WALK[idx]; break;
            }
        }

        BufferedImage img = Assets.crop(SHEET, frame[0], frame[1], frame[2], frame[3]);
        double scale = size / (double) CELL_H;
        double drawW = CELL_W * scale;
        double drawH = size;
        double drawX = x + (size - drawW) / 2.0;
        double drawY = y;

        // ALttP-style drop shadow under the feet
        if (anim != Anim.DEAD) {
            g.setColor(new java.awt.Color(0, 0, 0, 70));
            g.fillOval((int) (x + size * 0.16), (int) (y + size * 0.84), (int) (size * 0.68), (int) (size * 0.20));
        }

        // Upward swings arc over the head, so the blade goes behind the body.
        boolean swordBehind = anim == Anim.ATTACK && facing == Direction.UP;
        if (swordBehind) drawWeapon(g, x, y, size, facing, animFrame, weapon);

        if (mirror) {
            g.drawImage(img, (int) (drawX + drawW), (int) drawY, (int) -drawW, (int) drawH, null);
        } else {
            g.drawImage(img, (int) drawX, (int) drawY, (int) drawW, (int) drawH, null);
        }

        if (anim == Anim.ATTACK && !swordBehind) drawWeapon(g, x, y, size, facing, animFrame, weapon);
    }

    /** SNES-style swing: the equipped weapon's sprite sweeps a 90-degree arc
     *  across the three attack frames, rotating around the hero's hands and
     *  reaching past the body - matching getAttackHitbox()'s reach. */
    private static void drawWeapon(Graphics2D g, double x, double y, int size, Direction facing, int animFrame, Weapon weapon) {
        BufferedImage sprite = Assets.get(weapon.sprite);
        int f = Math.min(Math.floorMod(animFrame, 3), 2);
        double deg;
        switch (facing) {
            case DOWN: deg = 90 + 45 * f; break;   // east -> south
            case UP: deg = 90 - 45 * f; break;     // east -> north
            case RIGHT: deg = 45 * f; break;       // north -> east
            default: deg = -45 * f; break;         // LEFT: north -> west
        }
        double pivotX = x + size / 2.0;
        double pivotY = y + size * 0.55;
        double len = size * weapon.lengthScale;
        double wid = len * sprite.getWidth() / (double) sprite.getHeight();
        java.awt.geom.AffineTransform old = g.getTransform();
        g.translate(pivotX, pivotY);
        g.rotate(Math.toRadians(deg));
        // sprite points up with the hilt at its bottom; hold it slightly away
        // from the body so the guard clears the hands
        g.drawImage(sprite, (int) Math.round(-wid / 2), (int) Math.round(-len - size * 0.08),
                (int) Math.round(wid), (int) Math.round(len), null);
        g.setTransform(old);
    }
}
