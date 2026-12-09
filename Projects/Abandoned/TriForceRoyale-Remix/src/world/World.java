package world;

import java.io.File;
import java.util.HashMap;
import java.util.Map;

/** Loads every room from src/maps/*.tmx (Tiled maps). Room layout,
 *  collision, exits and entity spawns all come from those files - see
 *  tools/MapGenerator.java for how they were produced. */
public class World {
    public final Map<String, Room> rooms = new HashMap<>();
    // The adventure opens ALttP-style: waking up inside Link's house.
    public static final String START_ROOM = "house_inside";

    private static final String[] ROOM_IDS = {
            "house_inside", "link_house", "hyrule", "forest_scene", "battle_scene", "hiddenpath",
            "kerker", "kerker2", "kerker3", "kerker4"
    };

    public World() {
        File mapsDir = new File("src/maps");
        for (String id : ROOM_IDS) {
            File tmxFile = new File(mapsDir, id + ".tmx");
            TiledMap map = TmxLoader.load(tmxFile.getPath());
            rooms.put(id, new Room(id, map, mapsDir));
        }
    }

    public Room get(String id) {
        return rooms.get(id);
    }
}
