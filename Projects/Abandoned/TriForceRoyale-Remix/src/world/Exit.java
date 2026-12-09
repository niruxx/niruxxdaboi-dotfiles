package world;

/** A doorway on one edge of a Room. gateStart/gateEnd are fractions (0..1)
 *  along that edge marking the walkable opening; outside that range the
 *  edge behaves like a solid wall. */
public class Exit {
    public final String targetRoomId;
    public final double gateStart;
    public final double gateEnd;

    public Exit(String targetRoomId, double gateStart, double gateEnd) {
        this.targetRoomId = targetRoomId;
        this.gateStart = gateStart;
        this.gateEnd = gateEnd;
    }
}
