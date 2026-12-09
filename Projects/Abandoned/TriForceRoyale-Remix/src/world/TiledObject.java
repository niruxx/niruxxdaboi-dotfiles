package world;

import java.util.HashMap;
import java.util.Map;

/** One <object> from a Tiled object layer. */
public class TiledObject {
    public int id;
    public String name = "";
    public String type = "";
    public double x, y, width, height;
    public final Map<String, String> properties = new HashMap<>();

    public String prop(String key, String def) {
        return properties.getOrDefault(key, def);
    }
}
