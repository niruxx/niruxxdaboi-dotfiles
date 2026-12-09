package game;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.File;
import java.util.HashMap;
import java.util.Map;

/** Loads and caches every sprite sheet / background image used by the game. */
public class Assets {
    private static final Map<String, BufferedImage> cache = new HashMap<>();

    public static BufferedImage get(String name) {
        return cache.computeIfAbsent(name, Assets::load);
    }

    private static BufferedImage load(String name) {
        try {
            File f = new File("src/images/" + name);
            BufferedImage img = ImageIO.read(f);
            if (img == null) throw new RuntimeException("Could not decode image: " + name);
            return img;
        } catch (Exception e) {
            throw new RuntimeException("Failed to load image src/images/" + name, e);
        }
    }

    /** Safe sub-image crop, clamped to the source bounds so slightly-generous
     *  frame rectangles never throw a RasterFormatException. */
    public static BufferedImage crop(BufferedImage src, int x, int y, int w, int h) {
        int cw = Math.max(1, Math.min(w, src.getWidth() - x));
        int ch = Math.max(1, Math.min(h, src.getHeight() - y));
        return src.getSubimage(x, y, cw, ch);
    }
}
