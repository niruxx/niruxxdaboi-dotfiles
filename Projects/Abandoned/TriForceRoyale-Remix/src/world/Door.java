package world;

import java.awt.Rectangle;

/** A walk-in doorway inside a room (e.g. a house door): stepping into its
 *  rectangle teleports the player to spawnX/spawnY in the target room.
 *  Unlike Exit, it is not tied to a screen edge. */
public class Door {
    public final Rectangle bounds;
    public final String targetRoomId;
    public final double spawnX, spawnY;

    public Door(Rectangle bounds, String targetRoomId, double spawnX, double spawnY) {
        this.bounds = bounds;
        this.targetRoomId = targetRoomId;
        this.spawnX = spawnX;
        this.spawnY = spawnY;
    }
}
