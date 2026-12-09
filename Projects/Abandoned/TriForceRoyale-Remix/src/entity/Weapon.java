package entity;

/** Melee weapons the player can find in chests and equip from the inventory
 *  (Tab). Each defines the swing's damage, hitbox reach, timing, and which
 *  up-pointing sprite Player.drawWeapon rotates during the arc. */
public enum Weapon {
    SWORD("Sword", "sword.png", 1, 40, 0.28, 0.38, 0.68),
    BROADSWORD("Broadsword", "broadsword.png", 2, 46, 0.32, 0.55, 0.74),
    SPEAR("Spear", "spear.png", 1, 62, 0.26, 0.30, 0.95),
    HAMMER("War Hammer", "hammer.png", 3, 36, 0.38, 0.85, 0.62);

    public final String label;
    public final String sprite;
    public final int damage;
    public final int reach;
    public final double duration;
    public final double cooldown;
    /** Drawn blade length as a fraction of the player's sprite size. */
    public final double lengthScale;

    Weapon(String label, String sprite, int damage, int reach, double duration, double cooldown, double lengthScale) {
        this.label = label;
        this.sprite = sprite;
        this.damage = damage;
        this.reach = reach;
        this.duration = duration;
        this.cooldown = cooldown;
        this.lengthScale = lengthScale;
    }
}
