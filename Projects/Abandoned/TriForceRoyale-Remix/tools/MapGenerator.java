import javax.imageio.ImageIO;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.File;
import java.io.FileWriter;
import java.util.ArrayList;
import java.util.List;

/**
 * One-time offline tool: bakes each hand-painted room screen in src/images
 * into a Tiled-compatible tileset PNG (src/tilesets/) plus a .tmx map
 * (src/maps/) whose "ground" layer reproduces that art tile-for-tile, and
 * whose collision/exits/spawns object layers carry the room's walls,
 * doorways, enemies, pickups and bushes. Run again if the room list below
 * changes; otherwise the maps are meant to be hand-edited in the Tiled app.
 *
 * Usage: javac -d ../bin MapGenerator.java && java -cp ../bin MapGenerator
 * (run from the tools/ directory; paths below are relative to project root)
 */
public class MapGenerator {
    static final int TILE = 40, COLS = 18, ROWS = 16;
    static final int W = COLS * TILE, H = ROWS * TILE;

    public static void main(String[] args) throws Exception {
        List<RoomDef> rooms = buildRoomDefs();
        new File("src/tilesets").mkdirs();
        new File("src/maps").mkdirs();
        for (RoomDef r : rooms) {
            generate(r);
            System.out.println("Generated " + r.id + ".tmx");
        }
        System.out.println("Done. " + rooms.size() + " maps written to src/maps, tilesets to src/tilesets.");
    }

    // ------------------------------------------------------------- room data

    static List<RoomDef> buildRoomDefs() {
        List<RoomDef> rooms = new ArrayList<>();

        RoomDef linkHouse = new RoomDef("link_house", "link-house.png", null, "overworld.mp3");
        linkHouse.playerStart(0.5, 0.65, true);
        linkHouse.exit("UP", "hyrule", 0.30, 0.65);
        linkHouse.exit("DOWN", "battle_scene", 0.35, 0.70);
        linkHouse.exit("LEFT", "forest_scene", 0.0, 1.0);
        linkHouse.solid(0.29, 0.30, 0.37, 0.27);
        linkHouse.pickup("RUPEE", 0.20, 0.75);
        linkHouse.pickup("RUPEE", 0.78, 0.70);
        linkHouse.pickup("HEART", 0.50, 0.85);
        rooms.add(linkHouse);

        RoomDef hyrule = new RoomDef("hyrule", "hyrule.png", null, "castle.mp3");
        hyrule.exit("DOWN", "link_house", 0.42, 0.58);
        hyrule.solid(0.0, 0.0, 0.42, 0.30);
        hyrule.solid(0.58, 0.0, 0.42, 0.30);
        hyrule.solid(0.0, 0.0, 0.08, 1.0);
        hyrule.solid(0.92, 0.0, 0.08, 1.0);
        hyrule.pickup("RUPEE", 0.20, 0.55);
        hyrule.pickup("RUPEE", 0.25, 0.62);
        hyrule.pickup("RUPEE", 0.70, 0.55);
        hyrule.pickup("ARROW_AMMO", 0.50, 0.68);
        rooms.add(hyrule);

        RoomDef forest = new RoomDef("forest_scene", "forrest-scene.png", null, "overworld.mp3");
        forest.exit("RIGHT", "link_house", 0.0, 1.0);
        forest.solid(0.0, 0.0, 0.16, 1.0);
        forest.solid(0.34, 0.08, 0.30, 0.48);
        forest.solid(0.63, 0.02, 0.34, 0.45);
        forest.enemy("SOLDIER_BLUE", 0.55, 0.75, 58);
        forest.pickup("RUPEE", 0.30, 0.80);
        forest.pickup("BOMB_AMMO", 0.65, 0.85);
        forest.bush(0.45, 0.60);
        forest.bush(0.50, 0.62);
        rooms.add(forest);

        RoomDef battle = new RoomDef("battle_scene", "battle-scene.png", "battle-dark.png", "overworld.mp3");
        battle.exit("UP", "link_house", 0.39, 0.645);
        battle.exit("DOWN", "hiddenpath", 0.41, 0.59);
        battle.enemy("SOLDIER_BLUE", 0.25, 0.35, 58);
        battle.enemy("SOLDIER_BLUE", 0.70, 0.30, 58);
        battle.enemy("SOLDIER_WHITE", 0.50, 0.55, 58);
        battle.enemy("ARMOS", 0.50, 0.25, 66);
        battle.pickup("RUPEE", 0.15, 0.60);
        battle.pickup("RUPEE", 0.82, 0.65);
        rooms.add(battle);

        RoomDef hiddenPath = new RoomDef("hiddenpath", "hiddenpath.png", null, "cave.mp3");
        hiddenPath.exit("UP", "battle_scene", 0.30, 0.70);
        hiddenPath.exit("DOWN", "kerker", 0.18, 0.35);
        hiddenPath.pickup("RUPEE", 0.60, 0.20);
        hiddenPath.pickup("RUPEE", 0.75, 0.55);
        hiddenPath.pickup("FAIRY", 0.78, 0.22);
        rooms.add(hiddenPath);

        RoomDef kerker = new RoomDef("kerker", "kerker.png", null, "cave.mp3");
        kerker.exit("UP", "hiddenpath", 0.12, 0.30);
        kerker.enemy("SOLDIER_WHITE", 0.30, 0.65, 58);
        kerker.enemy("SOLDIER_WHITE", 0.55, 0.70, 58);
        kerker.enemy("BOSS", 0.72, 0.25, 96);
        rooms.add(kerker);

        return rooms;
    }

    // --------------------------------------------------------------- baking

    static void generate(RoomDef r) throws Exception {
        bakeTileset(r.sourceImage, "src/tilesets/" + r.id + ".png");
        if (r.clearedImage != null) {
            bakeTileset(r.clearedImage, "src/tilesets/" + r.id + "_cleared.png");
        }
        String tmx = buildTmx(r);
        try (FileWriter fw = new FileWriter("src/maps/" + r.id + ".tmx")) {
            fw.write(tmx);
        }
    }

    static void bakeTileset(String sourceName, String outPath) throws Exception {
        BufferedImage src = ImageIO.read(new File("src/images/" + sourceName));
        BufferedImage baked = new BufferedImage(W, H, BufferedImage.TYPE_INT_ARGB);
        Graphics2D g = baked.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
        g.setRenderingHint(RenderingHints.KEY_RENDERING, RenderingHints.VALUE_RENDER_QUALITY);
        g.drawImage(src, 0, 0, W, H, null);
        g.dispose();
        ImageIO.write(baked, "png", new File(outPath));
    }

    static String buildTmx(RoomDef r) {
        StringBuilder xml = new StringBuilder();
        xml.append("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n");
        xml.append(String.format("<map version=\"1.10\" orientation=\"orthogonal\" renderorder=\"right-down\" " +
                "width=\"%d\" height=\"%d\" tilewidth=\"%d\" tileheight=\"%d\" infinite=\"0\" nextlayerid=\"5\" nextobjectid=\"1000\">\n",
                COLS, ROWS, TILE, TILE));

        xml.append(" <properties>\n");
        xml.append("  <property name=\"music\" value=\"").append(r.music).append("\"/>\n");
        if (r.clearedImage != null) {
            xml.append("  <property name=\"clearedTileset\" value=\"").append(r.id).append("_cleared.png\"/>\n");
        }
        xml.append(" </properties>\n");

        xml.append(String.format(" <tileset firstgid=\"1\" name=\"%s\" tilewidth=\"%d\" tileheight=\"%d\" tilecount=\"%d\" columns=\"%d\">\n",
                r.id, TILE, TILE, COLS * ROWS, COLS));
        xml.append(String.format("  <image source=\"../tilesets/%s.png\" width=\"%d\" height=\"%d\"/>\n", r.id, W, H));
        xml.append(" </tileset>\n");

        xml.append(String.format(" <layer id=\"1\" name=\"ground\" width=\"%d\" height=\"%d\">\n", COLS, ROWS));
        xml.append("  <data encoding=\"csv\">\n");
        StringBuilder csv = new StringBuilder();
        int total = COLS * ROWS;
        for (int i = 1; i <= total; i++) {
            csv.append(i);
            if (i != total) csv.append(",");
            if (i % COLS == 0) csv.append("\n");
        }
        xml.append(csv);
        xml.append("  </data>\n");
        xml.append(" </layer>\n");

        int oid = 1;
        xml.append(" <objectgroup id=\"2\" name=\"collision\">\n");
        for (double[] s : r.solids) {
            xml.append(objRect(oid++, null, null, s[0] * W, s[1] * H, s[2] * W, s[3] * H, null));
        }
        xml.append(" </objectgroup>\n");

        xml.append(" <objectgroup id=\"3\" name=\"exits\">\n");
        for (ExitDef e : r.exits) {
            double x, y, w, h;
            switch (e.dir) {
                case "UP": x = e.gateStart * W; y = 0; w = (e.gateEnd - e.gateStart) * W; h = TILE; break;
                case "DOWN": x = e.gateStart * W; y = H - TILE; w = (e.gateEnd - e.gateStart) * W; h = TILE; break;
                case "LEFT": x = 0; y = e.gateStart * H; w = TILE; h = (e.gateEnd - e.gateStart) * H; break;
                default: x = W - TILE; y = e.gateStart * H; w = TILE; h = (e.gateEnd - e.gateStart) * H; break;
            }
            xml.append(objRect(oid++, e.dir, "exit", x, y, w, h, prop("target", e.target)));
        }
        xml.append(" </objectgroup>\n");

        xml.append(" <objectgroup id=\"4\" name=\"spawns\">\n");
        if (r.hasPlayerStart) {
            double px = r.playerStartFx * W - (r.playerStartCentered ? 26 : 0);
            double py = r.playerStartFy * H;
            xml.append(objRect(oid++, null, "player_start", px, py, 52, 52, null));
        }
        for (SpawnDef s : r.enemies) {
            xml.append(objRect(oid++, null, "enemy", s.fx * W, s.fy * H, s.size, s.size, prop("enemyType", s.subtype)));
        }
        for (SpawnDef s : r.pickups) {
            xml.append(objRect(oid++, null, "pickup", s.fx * W, s.fy * H, 30, 30, prop("pickupType", s.subtype)));
        }
        for (double[] b : r.bushes) {
            xml.append(objRect(oid++, null, "bush", b[0] * W, b[1] * H, 26, 26, null));
        }
        xml.append(" </objectgroup>\n");

        xml.append("</map>\n");
        return xml.toString();
    }

    static String prop(String name, String value) {
        return "   <properties>\n    <property name=\"" + name + "\" value=\"" + value + "\"/>\n   </properties>\n";
    }

    static String objRect(int id, String name, String type, double x, double y, double w, double h, String propsXml) {
        StringBuilder sb = new StringBuilder();
        sb.append("  <object id=\"").append(id).append("\"");
        if (name != null) sb.append(" name=\"").append(name).append("\"");
        if (type != null) sb.append(" type=\"").append(type).append("\"");
        sb.append(String.format(" x=\"%.1f\" y=\"%.1f\" width=\"%.1f\" height=\"%.1f\"", x, y, w, h));
        if (propsXml == null) {
            sb.append("/>\n");
        } else {
            sb.append(">\n").append(propsXml).append("  </object>\n");
        }
        return sb.toString();
    }

    // ------------------------------------------------------------ data types

    static class RoomDef {
        String id, sourceImage, clearedImage, music;
        boolean hasPlayerStart = false, playerStartCentered = false;
        double playerStartFx, playerStartFy;
        List<ExitDef> exits = new ArrayList<>();
        List<double[]> solids = new ArrayList<>();
        List<SpawnDef> enemies = new ArrayList<>();
        List<SpawnDef> pickups = new ArrayList<>();
        List<double[]> bushes = new ArrayList<>();

        RoomDef(String id, String sourceImage, String clearedImage, String music) {
            this.id = id;
            this.sourceImage = sourceImage;
            this.clearedImage = clearedImage;
            this.music = music;
        }

        void playerStart(double fx, double fy, boolean centeredX) {
            hasPlayerStart = true;
            playerStartFx = fx;
            playerStartFy = fy;
            playerStartCentered = centeredX;
        }

        void exit(String dir, String target, double gateStart, double gateEnd) {
            exits.add(new ExitDef(dir, target, gateStart, gateEnd));
        }

        void solid(double fx, double fy, double fw, double fh) {
            solids.add(new double[]{fx, fy, fw, fh});
        }

        void enemy(String type, double fx, double fy, int size) {
            enemies.add(new SpawnDef(type, fx, fy, size));
        }

        void pickup(String type, double fx, double fy) {
            pickups.add(new SpawnDef(type, fx, fy, 30));
        }

        void bush(double fx, double fy) {
            bushes.add(new double[]{fx, fy});
        }
    }

    static class ExitDef {
        String dir, target;
        double gateStart, gateEnd;
        ExitDef(String dir, String target, double gateStart, double gateEnd) {
            this.dir = dir; this.target = target; this.gateStart = gateStart; this.gateEnd = gateEnd;
        }
    }

    static class SpawnDef {
        String subtype;
        double fx, fy;
        int size;
        SpawnDef(String subtype, double fx, double fy, int size) {
            this.subtype = subtype; this.fx = fx; this.fy = fy; this.size = size;
        }
    }
}
