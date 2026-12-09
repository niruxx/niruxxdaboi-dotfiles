package world;

import org.w3c.dom.Document;
import org.w3c.dom.Element;
import org.w3c.dom.Node;
import org.w3c.dom.NodeList;

import javax.imageio.ImageIO;
import javax.xml.parsers.DocumentBuilder;
import javax.xml.parsers.DocumentBuilderFactory;
import java.io.File;
import java.util.ArrayList;
import java.util.List;

/** Minimal reader for the subset of the Tiled .tmx format this game uses:
 *  one embedded tileset, one CSV tile layer, and up to three object layers
 *  named "collision", "exits" and "spawns". */
public class TmxLoader {

    public static TiledMap load(String tmxPath) {
        try {
            File file = new File(tmxPath);
            DocumentBuilderFactory dbf = DocumentBuilderFactory.newInstance();
            DocumentBuilder db = dbf.newDocumentBuilder();
            Document doc = db.parse(file);
            doc.getDocumentElement().normalize();
            Element mapEl = doc.getDocumentElement();

            TiledMap map = new TiledMap();
            map.widthTiles = Integer.parseInt(mapEl.getAttribute("width"));
            map.heightTiles = Integer.parseInt(mapEl.getAttribute("height"));
            map.tileWidth = Integer.parseInt(mapEl.getAttribute("tilewidth"));
            map.tileHeight = Integer.parseInt(mapEl.getAttribute("tileheight"));

            Element propsEl = directChild(mapEl, "properties");
            if (propsEl != null) {
                for (Element p : directChildren(propsEl, "property")) {
                    map.properties.put(p.getAttribute("name"), p.getAttribute("value"));
                }
            }

            Element tilesetEl = directChild(mapEl, "tileset");
            map.tilesetColumns = Integer.parseInt(tilesetEl.getAttribute("columns"));
            Element imageEl = directChild(tilesetEl, "image");
            String source = imageEl.getAttribute("source");
            File imgFile = new File(file.getParentFile(), source);
            map.tilesetImage = ImageIO.read(imgFile);

            Element layerEl = directChild(mapEl, "layer");
            Element dataEl = directChild(layerEl, "data");
            String csv = dataEl.getTextContent().trim();
            String[] parts = csv.split("[,\\s]+");
            map.gids = new int[map.widthTiles * map.heightTiles];
            for (int i = 0; i < map.gids.length && i < parts.length; i++) {
                map.gids[i] = Integer.parseInt(parts[i].trim());
            }

            for (Element og : directChildren(mapEl, "objectgroup")) {
                String name = og.getAttribute("name");
                List<TiledObject> target;
                switch (name) {
                    case "collision": target = map.collisionObjects; break;
                    case "exits": target = map.exitObjects; break;
                    case "spawns": target = map.spawnObjects; break;
                    default: continue;
                }
                for (Element objEl : directChildren(og, "object")) {
                    TiledObject o = new TiledObject();
                    o.id = parseIntOr(objEl.getAttribute("id"), 0);
                    o.name = objEl.getAttribute("name");
                    o.type = objEl.getAttribute("type");
                    o.x = Double.parseDouble(objEl.getAttribute("x"));
                    o.y = Double.parseDouble(objEl.getAttribute("y"));
                    o.width = parseDoubleOr(objEl.getAttribute("width"), 0);
                    o.height = parseDoubleOr(objEl.getAttribute("height"), 0);
                    Element objPropsEl = directChild(objEl, "properties");
                    if (objPropsEl != null) {
                        for (Element p : directChildren(objPropsEl, "property")) {
                            o.properties.put(p.getAttribute("name"), p.getAttribute("value"));
                        }
                    }
                    target.add(o);
                }
            }

            return map;
        } catch (Exception e) {
            throw new RuntimeException("Failed to load Tiled map " + tmxPath, e);
        }
    }

    private static int parseIntOr(String s, int def) {
        try { return Integer.parseInt(s); } catch (Exception e) { return def; }
    }

    private static double parseDoubleOr(String s, double def) {
        try { return Double.parseDouble(s); } catch (Exception e) { return def; }
    }

    private static Element directChild(Element parent, String tag) {
        NodeList children = parent.getChildNodes();
        for (int i = 0; i < children.getLength(); i++) {
            Node n = children.item(i);
            if (n.getNodeType() == Node.ELEMENT_NODE && n.getNodeName().equals(tag)) {
                return (Element) n;
            }
        }
        return null;
    }

    private static List<Element> directChildren(Element parent, String tag) {
        List<Element> result = new ArrayList<>();
        NodeList children = parent.getChildNodes();
        for (int i = 0; i < children.getLength(); i++) {
            Node n = children.item(i);
            if (n.getNodeType() == Node.ELEMENT_NODE && n.getNodeName().equals(tag)) {
                result.add((Element) n);
            }
        }
        return result;
    }
}
