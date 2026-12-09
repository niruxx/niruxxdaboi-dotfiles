package world;

import java.awt.image.BufferedImage;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/** In-memory representation of a parsed .tmx file: one tile layer rendered
 *  from an embedded tileset image, plus object layers for collision, exits
 *  and entity spawns. Produced by TmxLoader. */
public class TiledMap {
    public int widthTiles, heightTiles, tileWidth, tileHeight;
    public BufferedImage tilesetImage;
    public int tilesetColumns;
    public int[] gids; // row-major, 0 = empty, else (localId+1)
    public final Map<String, String> properties = new HashMap<>();
    public final List<TiledObject> collisionObjects = new ArrayList<>();
    public final List<TiledObject> exitObjects = new ArrayList<>();
    public final List<TiledObject> spawnObjects = new ArrayList<>();

    public int pixelWidth() { return widthTiles * tileWidth; }
    public int pixelHeight() { return heightTiles * tileHeight; }
}
