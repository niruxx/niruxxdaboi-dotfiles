package world;

import entity.Bush;
import entity.Chest;
import entity.Enemy;
import entity.Pickup;

import javax.imageio.ImageIO;
import java.awt.Graphics2D;
import java.awt.Rectangle;
import java.awt.image.BufferedImage;
import java.io.File;
import java.util.ArrayList;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;

/** A single-screen room backed by a parsed Tiled map: a tile layer for the
 *  background art plus "collision", "exits" and "spawns" object layers. */
public class Room {
    public final String id;
    public final TiledMap map;
    public final String music;
    public final Map<Direction, Exit> exits = new EnumMap<>(Direction.class);
    public final List<Door> doors = new ArrayList<>();
    public final List<Rectangle> solidRects = new ArrayList<>();
    public final List<Enemy> enemies = new ArrayList<>();
    public final List<Pickup> pickups = new ArrayList<>();
    public final List<Bush> bushes = new ArrayList<>();
    public final List<Chest> chests = new ArrayList<>();
    public double playerStartX, playerStartY;
    public boolean visited = false;

    private BufferedImage clearedTilesetImage;

    public Room(String id, TiledMap map, File tmxDir) {
        this.id = id;
        this.map = map;
        this.music = map.properties.getOrDefault("music", "overworld.mp3");

        String clearedTileset = map.properties.get("clearedTileset");
        if (clearedTileset != null) {
            try {
                clearedTilesetImage = ImageIO.read(new File(tmxDir, "../tilesets/" + clearedTileset));
            } catch (Exception e) {
                throw new RuntimeException("Failed to load cleared tileset for room " + id, e);
            }
        }

        int pw = map.pixelWidth(), ph = map.pixelHeight();

        for (TiledObject o : map.collisionObjects) {
            solidRects.add(new Rectangle((int) o.x, (int) o.y, (int) o.width, (int) o.height));
        }

        for (TiledObject o : map.exitObjects) {
            if ("door".equals(o.type)) {
                doors.add(new Door(
                        new Rectangle((int) o.x, (int) o.y, (int) o.width, (int) o.height),
                        o.prop("target", ""),
                        Double.parseDouble(o.prop("spawnX", "0")),
                        Double.parseDouble(o.prop("spawnY", "0"))));
                continue;
            }
            Direction dir;
            if (o.x <= 0) dir = Direction.LEFT;
            else if (o.x + o.width >= pw) dir = Direction.RIGHT;
            else if (o.y <= 0) dir = Direction.UP;
            else dir = Direction.DOWN;

            double gateStart, gateEnd;
            if (dir == Direction.UP || dir == Direction.DOWN) {
                gateStart = o.x / pw;
                gateEnd = (o.x + o.width) / pw;
            } else {
                gateStart = o.y / ph;
                gateEnd = (o.y + o.height) / ph;
            }
            exits.put(dir, new Exit(o.prop("target", ""), gateStart, gateEnd));
        }

        for (TiledObject o : map.spawnObjects) {
            switch (o.type) {
                case "player_start":
                    playerStartX = o.x;
                    playerStartY = o.y;
                    break;
                case "enemy": {
                    Enemy.EnemyType type = Enemy.EnemyType.valueOf(o.prop("enemyType", "SOLDIER_BLUE"));
                    double hpMult = Double.parseDouble(o.prop("hpMult", "1.0"));
                    double dmgMult = Double.parseDouble(o.prop("dmgMult", "1.0"));
                    enemies.add(new Enemy(type, o.x, o.y, (int) o.width, hpMult, dmgMult));
                    break;
                }
                case "pickup": {
                    Pickup.Type type = Pickup.Type.valueOf(o.prop("pickupType", "RUPEE"));
                    pickups.add(new Pickup(type, o.x, o.y, (int) o.width));
                    break;
                }
                case "bush":
                    bushes.add(new Bush(o.x, o.y, (int) o.width));
                    break;
                case "chest": {
                    Chest chest = new Chest(o.x, o.y, (int) o.width);
                    chests.add(chest);
                    // chests block movement (opened or not), like ALttP
                    solidRects.add(new Rectangle((int) o.x, (int) o.y, (int) o.width, (int) o.height));
                    break;
                }
                default:
                    break;
            }
        }
    }

    public boolean allEnemiesDead() {
        for (Enemy e : enemies) if (e.alive) return false;
        return true;
    }

    private BufferedImage currentTilesetImage() {
        if (clearedTilesetImage != null && allEnemiesDead()) return clearedTilesetImage;
        return map.tilesetImage;
    }

    public void render(Graphics2D g) {
        BufferedImage tileset = currentTilesetImage();
        int tw = map.tileWidth, th = map.tileHeight;
        for (int row = 0; row < map.heightTiles; row++) {
            for (int col = 0; col < map.widthTiles; col++) {
                int gid = map.gids[row * map.widthTiles + col];
                if (gid == 0) continue;
                int localId = gid - 1;
                int tCol = localId % map.tilesetColumns;
                int tRow = localId / map.tilesetColumns;
                int sx = tCol * tw, sy = tRow * th;
                int dx = col * tw, dy = row * th;
                g.drawImage(tileset, dx, dy, dx + tw, dy + th, sx, sy, sx + tw, sy + th, null);
            }
        }
    }
}
