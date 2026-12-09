import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.File;
import java.io.PrintWriter;
import java.util.ArrayList;
import java.util.List;
import java.util.Random;

/**
 * Generates every SNES-style (A Link To The Past inspired) asset for the game:
 * the player spritesheet, sword / arrow / bomb / bush art, all 1920x1080
 * scene tilesets, AND the matching src/maps/*.tmx files - so painted walls,
 * water and furniture always line up with the collision/exit/door rectangles.
 *
 * Scenes are drawn on a 480x270 "native pixel" canvas and upscaled x4, which
 * makes one 60px map tile a 15px native tile - the same chunky pixel density
 * as the SNES original. Sprites stay at x2 (their cells are already fine).
 *
 * Run:  javac -d build_tools tools/ArtGen.java && java -cp build_tools ArtGen
 */
public class ArtGen {

    static final int SCALE = 4;          // native -> screen for scenes
    static final int NW = 480, NH = 270; // native scene size (x4 -> 1920x1080)

    // ------------------------------------------------------------ tiny canvas

    /** ARGB pixel canvas with manual alpha-blend helpers. */
    static class Canvas {
        final int w, h;
        final int[] px;

        Canvas(int w, int h) {
            this.w = w;
            this.h = h;
            this.px = new int[w * h];
        }

        void set(int x, int y, int argb) {
            if (x < 0 || y < 0 || x >= w || y >= h) return;
            px[y * w + x] = argb;
        }

        int get(int x, int y) {
            if (x < 0 || y < 0 || x >= w || y >= h) return 0;
            return px[y * w + x];
        }

        void blend(int x, int y, int rgb, int alpha) {
            if (x < 0 || y < 0 || x >= w || y >= h || alpha <= 0) return;
            int dst = px[y * w + x];
            int dr = (dst >> 16) & 255, dg = (dst >> 8) & 255, db = dst & 255;
            int sr = (rgb >> 16) & 255, sg = (rgb >> 8) & 255, sb = rgb & 255;
            int r = (sr * alpha + dr * (255 - alpha)) / 255;
            int g = (sg * alpha + dg * (255 - alpha)) / 255;
            int b = (sb * alpha + db * (255 - alpha)) / 255;
            px[y * w + x] = 0xFF000000 | (r << 16) | (g << 8) | b;
        }

        void fillRect(int x, int y, int rw, int rh, int argb) {
            for (int yy = y; yy < y + rh; yy++)
                for (int xx = x; xx < x + rw; xx++)
                    set(xx, yy, argb);
        }

        void blendRect(int x, int y, int rw, int rh, int rgb, int alpha) {
            for (int yy = y; yy < y + rh; yy++)
                for (int xx = x; xx < x + rw; xx++)
                    blend(xx, yy, rgb, alpha);
        }

        void fillEllipse(double cx, double cy, double rx, double ry, int argb) {
            for (int yy = (int) (cy - ry); yy <= cy + ry; yy++)
                for (int xx = (int) (cx - rx); xx <= cx + rx; xx++) {
                    double dx = (xx - cx) / rx, dy = (yy - cy) / ry;
                    if (dx * dx + dy * dy <= 1.0) set(xx, yy, argb);
                }
        }

        void blendEllipse(double cx, double cy, double rx, double ry, int rgb, int alpha) {
            for (int yy = (int) (cy - ry); yy <= cy + ry; yy++)
                for (int xx = (int) (cx - rx); xx <= cx + rx; xx++) {
                    double dx = (xx - cx) / rx, dy = (yy - cy) / ry;
                    if (dx * dx + dy * dy <= 1.0) blend(xx, yy, rgb, alpha);
                }
        }

        void glow(double cx, double cy, double r, int rgb, int maxAlpha) {
            for (int yy = (int) (cy - r); yy <= cy + r; yy++)
                for (int xx = (int) (cx - r); xx <= cx + r; xx++) {
                    double d = Math.hypot(xx - cx, yy - cy) / r;
                    if (d <= 1.0) blend(xx, yy, rgb, (int) (maxAlpha * (1 - d)));
                }
        }

        BufferedImage toImage(int scale) {
            BufferedImage img = new BufferedImage(w * scale, h * scale, BufferedImage.TYPE_INT_ARGB);
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++) {
                    int c = px[y * w + x];
                    for (int sy = 0; sy < scale; sy++)
                        for (int sx = 0; sx < scale; sx++)
                            img.setRGB(x * scale + sx, y * scale + sy, c);
                }
            return img;
        }
    }

    static void save(BufferedImage img, String path) throws Exception {
        File f = new File(path);
        f.getParentFile().mkdirs();
        ImageIO.write(img, "png", f);
        System.out.println("wrote " + path + "  (" + img.getWidth() + "x" + img.getHeight() + ")");
    }

    static int rgb(int r, int g, int b) { return 0xFF000000 | (r << 16) | (g << 8) | b; }

    static int lerpCol(int a, int b, double t) {
        int ar = (a >> 16) & 255, ag = (a >> 8) & 255, ab = a & 255;
        int br = (b >> 16) & 255, bg = (b >> 8) & 255, bb = b & 255;
        return rgb((int) (ar + (br - ar) * t), (int) (ag + (bg - ag) * t), (int) (ab + (bb - ab) * t));
    }

    static int scaleCol(int argb, double f) {
        int r = Math.min(255, (int) (((argb >> 16) & 255) * f));
        int g = Math.min(255, (int) (((argb >> 8) & 255) * f));
        int b = Math.min(255, (int) ((argb & 255) * f));
        return 0xFF000000 | (r << 16) | (g << 8) | b;
    }

    static double hash01(int x, int y, long seed) {
        long h = seed ^ (x * 0x9E3779B97F4A7C15L) ^ (y * 0xC2B2AE3D27D4EB4FL);
        h *= 0xBF58476D1CE4E5B9L; h ^= h >>> 27; h *= 0x94D049BB133111EBL; h ^= h >>> 31;
        return (h >>> 11) / (double) (1L << 53);
    }

    /** Smooth value noise in [0,1]; drives large-scale ground patchiness so
     *  terrain reads as soft meadow/stone variation instead of uniform speckle. */
    static double vnoise(int x, int y, int cell, long seed) {
        int gx = Math.floorDiv(x, cell), gy = Math.floorDiv(y, cell);
        double fx = (x - gx * cell) / (double) cell, fy = (y - gy * cell) / (double) cell;
        double ux = fx * fx * (3 - 2 * fx), uy = fy * fy * (3 - 2 * fy);
        double a = hash01(gx, gy, seed), b = hash01(gx + 1, gy, seed);
        double c0 = hash01(gx, gy + 1, seed), d = hash01(gx + 1, gy + 1, seed);
        return a + (b - a) * ux + (c0 - a) * uy + (a - b - c0 + d) * ux * uy;
    }

    /** Modern sprite finish ("selout" + rim light): outline pixels along the
     *  lit top/side silhouette get recolored toward the body color next to
     *  them instead of staying flat black, and body pixels sitting on a
     *  bottom outline pick up a hint of ambient occlusion. */
    static void polishSprite(Canvas c) {
        int[] src = c.px.clone();
        for (int y = 0; y < c.h; y++)
            for (int x = 0; x < c.w; x++) {
                int p = src[y * c.w + x];
                if (p == 0) continue;
                int above = y > 0 ? src[(y - 1) * c.w + x] : 0;
                int below = y < c.h - 1 ? src[(y + 1) * c.w + x] : 0;
                int left = x > 0 ? src[y * c.w + x - 1] : 0;
                int right = x < c.w - 1 ? src[y * c.w + x + 1] : 0;
                if (p == OUT) {
                    if (above == 0 && below != 0 && below != OUT) {
                        c.px[y * c.w + x] = scaleCol(below, 0.52);
                    } else if (left == 0 && right != 0 && right != OUT) {
                        c.px[y * c.w + x] = scaleCol(right, 0.44);
                    } else if (right == 0 && left != 0 && left != OUT) {
                        c.px[y * c.w + x] = scaleCol(left, 0.44);
                    }
                } else if (below == OUT && (y + 2 >= c.h || src[(y + 2) * c.w + x] == 0)) {
                    c.px[y * c.w + x] = scaleCol(p, 0.90);
                }
            }
    }

    /** Modern lighting pass baked into every finished scene: warm sunlight
     *  falling from the top of the screen plus a cool corner vignette. */
    static void finishScene(Canvas c, boolean outdoor) {
        int warm = rgb(255, 238, 180), cool = rgb(10, 16, 34);
        for (int y = 0; y < c.h; y++) {
            int sun = (int) ((outdoor ? 22 : 10) * (1 - y / (double) c.h));
            for (int x = 0; x < c.w; x++) {
                if (sun > 0) c.blend(x, y, warm, sun);
                double dx = (x - c.w / 2.0) / (c.w / 2.0), dy = (y - c.h / 2.0) / (c.h / 2.0);
                double d = dx * dx + dy * dy;
                if (d > 0.5) c.blend(x, y, cool, (int) ((d - 0.5) * (outdoor ? 40 : 62)));
            }
        }
    }

    // ---------------------------------------------------------------- palette
    // Modern-indie sprite ramp: soft plum outline instead of near-black, cool
    // hue-shifted shadows, and warmer saturated lights.

    static final int OUT   = rgb(40, 30, 48);
    static final int TUN_L = rgb(128, 202, 82);
    static final int TUN_M = rgb(58, 148, 74);
    static final int TUN_D = rgb(32, 102, 72);
    static final int HAIR  = rgb(250, 202, 96);
    static final int HAIR_D= rgb(200, 136, 54);
    static final int SKIN  = rgb(255, 221, 178);
    static final int SKIN_D= rgb(226, 160, 112);
    static final int EYE   = rgb(30, 34, 54);
    static final int WHITE = rgb(250, 250, 250);
    static final int BOOT  = rgb(148, 94, 48);
    static final int BOOT_D= rgb(98, 60, 36);
    static final int GOLD  = rgb(255, 198, 74);
    static final int SHLD  = rgb(74, 118, 218);
    static final int SHLD_R= rgb(228, 234, 246);
    static final int SCARF = rgb(222, 70, 54);
    static final int SCARF_D = rgb(164, 42, 38);

    static int legend(char c) {
        switch (c) {
            case 'k': return OUT;
            case 'g': return TUN_L;
            case 'G': return TUN_M;
            case 'd': return TUN_D;
            case 'h': return HAIR;
            case 'H': return HAIR_D;
            case 's': return SKIN;
            case 'S': return SKIN_D;
            case 'e': return EYE;
            case 'w': return WHITE;
            case 'b': return BOOT;
            case 'B': return BOOT_D;
            case 'y': return GOLD;
            case 'p': return SHLD;
            case 'P': return SHLD_R;
            case 'r': return SCARF;
            case 'R': return SCARF_D;
            default: return 0;
        }
    }

    static void paintGrid(Canvas c, String[] grid, int ox, int oy) {
        if (grid.length != 20) throw new IllegalStateException("grid rows " + grid.length);
        for (int y = 0; y < 20; y++) {
            if (grid[y].length() != 16) throw new IllegalStateException("row " + y + " len " + grid[y].length() + " -> " + grid[y]);
            for (int x = 0; x < 16; x++) {
                int col = legend(grid[y].charAt(x));
                if (col != 0) c.set(ox + x, oy + y, col);
            }
        }
    }

    // ---------------------------------------------------------- player sprites
    // 4x7 sheet of 32x40 cells (16x20 native @2x); layout matches Player.java.

    static final String[] D_STAND = {
        "................",
        "....kkkkkkkk....",
        "...kggggggggk...",
        "..kddddddddddk..",
        ".kkGGGGGGGGGGkk.",
        ".khhhhhhhhhhhGk.",
        ".khssssssssssGk.",
        ".kHsewsssweshGk.",
        "..krrrrRRrrrrk..",
        "..kGGyGGGGGGGk..",
        ".kgGGGydGGGGGgk.",
        ".kgGGGGdyGGGGgk.",
        ".kskGGGGGGyGksk.",
        "..kkGyyyyyyGkk..",
        "...kGGGGGGGGk...",
        "...kGGGkkGGGk...",
        "...kssk..kssk...",
        "...kbbk..kbbk...",
        "..kbbBk..kbbBk..",
        "..kkkkk..kkkkk..",
    };

    static final String[] D_WALK_A = {
        "................",
        "....kkkkkkkk....",
        "...kggggggggk...",
        "..kddddddddddk..",
        ".kkGGGGGGGGGGkk.",
        ".khhhhhhhhhhhGk.",
        ".khssssssssssGk.",
        ".kHsewsssweshGk.",
        "..krrrrRRrrrrk..",
        "..kGGyGGGGGGGk..",
        ".kgGGGydGGGGGgk.",
        ".kgGGGGdyGGGGgk.",
        ".kskGGGGGGyGksk.",
        "..kkGyyyyyyGkk..",
        "...kGGGGGGGGk...",
        "...kGGGkkGGGk...",
        "...kssk.kbbk....",
        "...kbbk.kbBk....",
        "..kbbBk.kkkk....",
        "..kkkkk.........",
    };

    static final String[] D_WALK_B = {
        "................",
        "....kkkkkkkk....",
        "...kggggggggk...",
        "..kddddddddddk..",
        ".kkGGGGGGGGGGkk.",
        ".khhhhhhhhhhhGk.",
        ".khssssssssssGk.",
        ".kHsewsssweshGk.",
        "..krrrrRRrrrrk..",
        "..kGGyGGGGGGGk..",
        ".kgGGGydGGGGGgk.",
        ".kgGGGGdyGGGGgk.",
        ".kskGGGGGGyGksk.",
        "..kkGyyyyyyGkk..",
        "...kGGGGGGGGk...",
        "...kGGGkkGGGk...",
        "....kbbk.kssk...",
        "....kBbk.kbbk...",
        "....kkkk.kbBbk..",
        ".........kkkkk..",
    };

    static final String[] U_STAND = {
        "................",
        "....kkkkkkkk....",
        "...kggggggggk...",
        "..kggggggggggk..",
        "..kddddddddddk..",
        ".kkGGGGGGGGGGkk.",
        ".khhhhhkGGkhhhk.",
        ".kHhhhhkGGkhhHk.",
        "..kHhhhkGGkhHk..",
        "..kGGyGGGGGGGk..",
        ".kgGGGkPPPPPkgk.",
        ".kgGGkPpppppPkk.",
        ".kskGkPpppppPk..",
        "..kkGkPpppppPk..",
        "...kGGkPPPPPk...",
        "...kGGGkkGGGk...",
        "...kssk..kssk...",
        "...kbbk..kbbk...",
        "..kbbBk..kbbBk..",
        "..kkkkk..kkkkk..",
    };

    static final String[] U_WALK_A = {
        "................",
        "....kkkkkkkk....",
        "...kggggggggk...",
        "..kggggggggggk..",
        "..kddddddddddk..",
        ".kkGGGGGGGGGGkk.",
        ".khhhhhkGGkhhhk.",
        ".kHhhhhkGGkhhHk.",
        "..kHhhhkGGkhHk..",
        "..kGGyGGGGGGGk..",
        ".kgGGGkPPPPPkgk.",
        ".kgGGkPpppppPkk.",
        ".kskGkPpppppPk..",
        "..kkGkPpppppPk..",
        "...kGGkPPPPPk...",
        "...kGGGkkGGGk...",
        "...kssk.kbbk....",
        "...kbbk.kbBk....",
        "..kbbBk.kkkk....",
        "..kkkkk.........",
    };

    static final String[] U_WALK_B = {
        "................",
        "....kkkkkkkk....",
        "...kggggggggk...",
        "..kggggggggggk..",
        "..kddddddddddk..",
        ".kkGGGGGGGGGGkk.",
        ".khhhhhkGGkhhhk.",
        ".kHhhhhkGGkhhHk.",
        "..kHhhhkGGkhHk..",
        "..kGGyGGGGGGGk..",
        ".kgGGGkPPPPPkgk.",
        ".kgGGkPpppppPkk.",
        ".kskGkPpppppPk..",
        "..kkGkPpppppPk..",
        "...kGGkPPPPPk...",
        "...kGGGkkGGGk...",
        "....kbbk.kssk...",
        "....kBbk.kbbk...",
        "....kkkk.kbBbk..",
        ".........kkkkk..",
    };

    static final String[] R_STAND = {
        "................",
        "....kkkkkkkk....",
        "...kggggggggk...",
        "..kggggggggggk..",
        "..kdddddddddkk..",
        "kGkGGGGGGGGGGk..",
        "kGkhhhhhhhhhsk..",
        ".khHhhssssewsk..",
        "..kHhssrrrRRk...",
        "..kkGGGGrGGGk...",
        "..kgGGyGGGGGdk..",
        "..kgGGGyGGbbdk..",
        "...kGGksskGdk...",
        "...kGyyyyyyGk...",
        "...kGGGGGGGGk...",
        "....kGGGGGGk....",
        "....kssssk......",
        "....kbbbbk......",
        "...kbbBBbbk.....",
        "...kkkkkkkk.....",
    };

    static final String[] R_WALK_A = {
        "................",
        "....kkkkkkkk....",
        "...kggggggggk...",
        "..kggggggggggk..",
        "..kdddddddddkk..",
        "kGkGGGGGGGGGGk..",
        "kGkhhhhhhhhhsk..",
        ".khHhhssssewsk..",
        "..kHhssrrrRRk...",
        "..kkGGGGrGGGk...",
        "..kgGGyGGGGGdk..",
        "..kgGGGyGGbbdk..",
        "...kGGksskGdk...",
        "...kGyyyyyyGk...",
        "...kGGGGGGGGk...",
        "....kGGGGGGk....",
        "...kssk.kssk....",
        "..kbbk...kbbk...",
        ".kbBbk....kbBk..",
        ".kkkk......kkk..",
    };

    static final String[] R_WALK_B = {
        "................",
        "....kkkkkkkk....",
        "...kggggggggk...",
        "..kggggggggggk..",
        "..kdddddddddkk..",
        "kGkGGGGGGGGGGk..",
        "kGkhhhhhhhhhsk..",
        ".khHhhssssewsk..",
        "..kHhssrrrRRk...",
        "..kkGGGGrGGGk...",
        "..kgGGyGGGGGdk..",
        "..kgGGGyGGbbdk..",
        "...kGGksskGdk...",
        "...kGyyyyyyGk...",
        "...kGGGGGGGGk...",
        "....kGGGGGGk....",
        ".....kssssk.....",
        ".....kbbbk......",
        "....kbBBbbk.....",
        "....kkkkkkk.....",
    };

    static final String[] D_ATTACK = {
        "................",
        "....kkkkkkkk....",
        "...kggggggggk...",
        "..kddddddddddk..",
        ".kkGGGGGGGGGGkk.",
        ".khhhhhhhhhhhGk.",
        ".khssssssssssGk.",
        ".kHsewsssweshGk.",
        "..krrrrRRrrrrk..",
        "..kGGyGGGGGGGk..",
        ".kgGGGGdGGGGGgk.",
        ".kgGGGGdyGGGgkk.",
        ".kskGGGGGGykssk.",
        "..kkGyyyyyyGkk..",
        "...kGGGGGGGGk...",
        "...kGGGkkGGGk...",
        "...kssk..kssk...",
        "...kbbk..kbbk...",
        "..kbbBk..kbbBk..",
        "..kkkkk..kkkkk..",
    };

    static final String[] U_ATTACK = {
        "................",
        "....kkkkkkkkkss.",
        "...kggggggggkks.",
        "..kggggggggggk..",
        "..kddddddddddk..",
        ".kkGGGGGGGGGGkk.",
        ".khhhhhkGGkhhhk.",
        ".kHhhhhkGGkhhHk.",
        "..kHhhhkGGkhHk..",
        "..kGGyGGGGGGGk..",
        ".kgGGGkPPPPPkkk.",
        ".kgGGkPpppppPk..",
        ".kskGkPpppppPk..",
        "..kkGkPpppppPk..",
        "...kGGkPPPPPk...",
        "...kGGGkkGGGk...",
        "...kssk..kssk...",
        "...kbbk..kbbk...",
        "..kbbBk..kbbBk..",
        "..kkkkk..kkkkk..",
    };

    static final String[] R_ATTACK = {
        "................",
        "....kkkkkkkk....",
        "...kggggggggk...",
        "..kggggggggggk..",
        "..kdddddddddkk..",
        "kGkGGGGGGGGGGk..",
        "kGkhhhhhhhhhsk..",
        ".khHhhssssewsk..",
        "..kHhssrrrRRk...",
        "..kkGGGGrGGGk...",
        "..kgGGyGGGGkkk..",
        "..kgGGGyGGkssk..",
        "...kGGGGGGkssk..",
        "...kGyyyyyyGkk..",
        "...kGGGGGGGGk...",
        "....kGGGGGGk....",
        "...kssk.kssk....",
        "...kbbk.kbbk....",
        "..kbbBk.kbBbk...",
        "..kkkkk.kkkkk...",
    };

    static final String[] DEAD_FLAT = {
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "......kkkk......",
        "....kkggggkk....",
        "...kgggggggdk...",
        "..kGgggggggGGk..",
        ".kGGhkGGGGGkhGk.",
        ".kGhhkGGGGGkhhk.",
        ".kkhskssssksskk.",
        "..kkskbBBbkskk..",
        "...kkkkkkkkkk...",
        "................",
    };

    static void genPlayer() throws Exception {
        Canvas sheet = new Canvas(64, 140);
        String[][][] rows = {
            {D_STAND, D_WALK_A, D_STAND, D_WALK_B},
            {U_STAND, U_WALK_A, U_STAND, U_WALK_B},
            {R_STAND, R_WALK_A, R_STAND, R_WALK_B},
            {D_ATTACK, D_ATTACK, D_ATTACK, null},
            {U_ATTACK, U_ATTACK, U_ATTACK, null},
            {R_ATTACK, R_ATTACK, R_ATTACK, null},
            {D_STAND, R_STAND, U_STAND, DEAD_FLAT},
        };
        for (int r = 0; r < rows.length; r++)
            for (int c = 0; c < 4; c++)
                if (rows[r][c] != null) paintGrid(sheet, rows[r][c], c * 16, r * 20);
        polishSprite(sheet);
        save(sheet.toImage(2), "src/images/player.png");
    }

    // ---------------------------------------------------------------- weapons

    static void genSword() throws Exception {
        Canvas c = new Canvas(7, 16);
        int steelL = rgb(232, 240, 252), steel = rgb(168, 184, 212), steelD = rgb(110, 126, 160);
        c.set(3, 0, steelL);
        for (int y = 1; y <= 10; y++) {
            c.set(2, y, steel);
            c.set(3, y, steelL);
            c.set(4, y, steelD);
        }
        c.set(3, 1, WHITE);
        for (int x = 1; x <= 5; x++) c.set(x, 11, GOLD);
        c.set(0, 11, rgb(160, 116, 32));
        c.set(6, 11, rgb(160, 116, 32));
        c.set(1, 12, GOLD);
        c.set(5, 12, GOLD);
        c.set(3, 12, rgb(60, 80, 160));
        c.set(3, 13, rgb(60, 80, 160));
        c.set(3, 14, rgb(44, 60, 128));
        c.set(3, 15, GOLD);
        polishSprite(c);
        save(c.toImage(2), "src/images/sword.png");
    }

    /** Chest-loot weapons: same up-pointing layout as sword.png so
     *  Player.drawWeapon can rotate any of them around the hands. */
    static void genBroadsword() throws Exception {
        Canvas c = new Canvas(9, 18);
        int steelL = rgb(236, 244, 255), steel = rgb(176, 192, 220), steelD = rgb(116, 132, 168);
        c.set(4, 0, steelL);
        for (int y = 1; y <= 11; y++) {
            c.set(2, y, steelD);
            c.set(3, y, steel);
            c.set(4, y, steelL);
            c.set(5, y, steel);
            c.set(6, y, steelD);
        }
        c.set(4, 1, WHITE);
        c.set(3, 2, WHITE);
        for (int x = 0; x <= 8; x++) c.set(x, 12, GOLD);
        c.set(0, 13, rgb(170, 122, 36));
        c.set(8, 13, rgb(170, 122, 36));
        c.set(4, 13, rgb(214, 52, 46)); // ruby
        for (int y = 13; y <= 16; y++) { c.set(3, y, rgb(96, 60, 30)); c.set(4, y, rgb(128, 82, 40)); c.set(5, y, rgb(96, 60, 30)); }
        c.set(4, 17, GOLD);
        polishSprite(c);
        save(c.toImage(2), "src/images/broadsword.png");
    }

    static void genSpear() throws Exception {
        Canvas c = new Canvas(7, 22);
        int steelL = rgb(236, 244, 255), steel = rgb(176, 192, 220);
        int wood = rgb(150, 100, 48), woodD = rgb(106, 68, 30);
        c.set(3, 0, steelL);
        c.set(2, 1, steel); c.set(3, 1, steelL); c.set(4, 1, steel);
        c.set(2, 2, steel); c.set(3, 2, WHITE); c.set(4, 2, steel);
        c.set(2, 3, steel); c.set(3, 3, steelL); c.set(4, 3, steel);
        c.set(3, 4, steel);
        c.set(3, 5, GOLD);
        c.set(3, 6, GOLD);
        for (int y = 7; y <= 21; y++) { c.set(3, y, y % 2 == 0 ? wood : woodD); c.set(2, y, wood); }
        c.set(2, 14, rgb(196, 60, 50)); c.set(3, 14, rgb(196, 60, 50)); // grip wrap
        c.set(2, 15, rgb(196, 60, 50)); c.set(3, 15, rgb(196, 60, 50));
        polishSprite(c);
        save(c.toImage(2), "src/images/spear.png");
    }

    static void genHammer() throws Exception {
        Canvas c = new Canvas(11, 18);
        int steelL = rgb(226, 234, 248), steel = rgb(160, 176, 204), steelD = rgb(104, 118, 152);
        for (int y = 1; y <= 6; y++)
            for (int x = 1; x <= 9; x++)
                c.set(x, y, y == 1 ? steelL : (y >= 5 ? steelD : steel));
        c.set(1, 1, steelD); c.set(9, 6, rgb(80, 92, 122));
        c.set(2, 2, WHITE); c.set(3, 2, WHITE);
        int wood = rgb(150, 100, 48), woodD = rgb(106, 68, 30);
        for (int y = 7; y <= 16; y++) { c.set(5, y, y % 2 == 0 ? wood : woodD); }
        c.set(5, 10, rgb(196, 60, 50)); c.set(5, 11, rgb(196, 60, 50)); // wrap
        c.set(5, 17, GOLD);
        polishSprite(c);
        save(c.toImage(2), "src/images/hammer.png");
    }

    /** Treasure chest, two 16x16 cells (closed at x0, open at x17) - the same
     *  sheet layout Bush/items use, cropped by entity.Chest. */
    static void genChest() throws Exception {
        Canvas c = new Canvas(34, 16);
        for (int cell = 0; cell < 2; cell++) {
            int ox = cell * 17;
            boolean open = cell == 1;
            int wood = rgb(158, 104, 52), woodL = rgb(186, 130, 68), woodD = rgb(118, 74, 36);
            c.fillRect(ox + 2, 6, 12, 9, OUT);
            c.fillRect(ox + 3, 7, 10, 7, wood);
            for (int x = ox + 3; x < ox + 13; x++) c.set(x, 7, woodL);
            c.fillRect(ox + 3, 12, 10, 2, woodD);
            for (int y = 7; y <= 13; y++) { c.set(ox + 5, y, GOLD); c.set(ox + 10, y, GOLD); }
            if (open) {
                c.fillRect(ox + 2, 1, 12, 4, OUT);
                c.fillRect(ox + 3, 2, 10, 2, woodD);
                c.fillRect(ox + 3, 5, 10, 2, rgb(20, 14, 24));
                c.set(ox + 7, 5, rgb(255, 230, 120));
                c.set(ox + 8, 6, rgb(255, 230, 120));
            } else {
                c.fillRect(ox + 2, 3, 12, 4, OUT);
                c.fillRect(ox + 3, 4, 10, 3, wood);
                for (int x = ox + 3; x < ox + 13; x++) c.set(x, 4, woodL);
                c.set(ox + 7, 8, GOLD);
                c.set(ox + 8, 8, GOLD);
                c.set(ox + 7, 9, rgb(170, 122, 36));
                c.set(ox + 8, 9, rgb(170, 122, 36));
            }
        }
        polishSprite(c);
        save(c.toImage(1), "src/images/chest.png");
    }

    static void genArrows() throws Exception {
        Canvas c = new Canvas(14, 14);
        int wood = rgb(150, 96, 44), woodD = rgb(104, 64, 26);
        int steel = rgb(210, 220, 236), steelD = rgb(130, 144, 172);
        c.set(6, 0, steel);
        c.set(7, 0, steel);
        c.set(5, 1, steel); c.set(6, 1, WHITE); c.set(7, 1, steel); c.set(8, 1, steelD);
        c.set(5, 2, steelD); c.set(6, 2, steel); c.set(7, 2, steelD); c.set(8, 2, steelD);
        for (int y = 3; y <= 10; y++) { c.set(6, y, wood); c.set(7, y, woodD); }
        int f = rgb(216, 64, 56), fd = rgb(150, 34, 30);
        c.set(5, 9, f); c.set(8, 9, fd);
        c.set(4, 10, f); c.set(5, 10, f); c.set(8, 10, fd); c.set(9, 10, fd);
        c.set(4, 11, f); c.set(5, 11, f); c.set(6, 11, wood); c.set(7, 11, woodD); c.set(8, 11, fd); c.set(9, 11, fd);
        c.set(5, 12, f); c.set(6, 12, f); c.set(7, 12, fd); c.set(8, 12, fd);
        polishSprite(c);
        save(c.toImage(2), "src/images/arrows.png");
    }

    static void genBombs() throws Exception {
        Canvas c = new Canvas(53, 20); // -> 106x40 (Bomb.java crop layout)
        int body = rgb(46, 58, 96), bodyD = rgb(28, 36, 64), bodyL = rgb(92, 110, 160);
        c.fillEllipse(6, 12, 5, 5.5, OUT);
        c.fillEllipse(6, 12, 4, 4.5, body);
        c.blendEllipse(7.5, 13.5, 2.5, 2.5, bodyD, 200);
        c.blendEllipse(4.5, 10, 1.8, 1.8, bodyL, 220);
        c.set(4, 9, WHITE);
        c.fillRect(5, 5, 3, 2, rgb(120, 120, 132));
        c.set(8, 4, rgb(150, 96, 44));
        c.set(9, 3, rgb(150, 96, 44));
        c.set(10, 2, rgb(255, 220, 90));
        c.set(11, 2, rgb(255, 140, 40));
        c.set(10, 1, rgb(255, 140, 40));
        drawBurst(c, 12 + 8, 10, 7, false);
        drawBurst(c, 29 + 12, 10, 9.5, true);
        polishSprite(c);
        save(c.toImage(2), "src/images/bombs.png");
    }

    static void drawBurst(Canvas c, double cx, double cy, double r, boolean big) {
        Random rng = new Random(big ? 7 : 3);
        int red = rgb(216, 70, 30), org = rgb(248, 148, 40), yel = rgb(255, 220, 96);
        c.fillEllipse(cx, cy, r, r * 0.95, red);
        c.fillEllipse(cx, cy, r * 0.72, r * 0.68, org);
        c.fillEllipse(cx, cy, r * 0.42, r * 0.4, yel);
        c.blendEllipse(cx, cy, r * 0.2, r * 0.2, WHITE, 230);
        for (int i = 0; i < (big ? 10 : 7); i++) {
            double a = rng.nextDouble() * Math.PI * 2;
            double d = r * (0.95 + rng.nextDouble() * 0.35);
            c.fillEllipse(cx + Math.cos(a) * d, cy + Math.sin(a) * d, 1.6, 1.6, i % 2 == 0 ? org : yel);
        }
    }

    static void genItems() throws Exception {
        Canvas c = new Canvas(34, 16);
        int lf = rgb(52, 128, 52), lfL = rgb(104, 180, 76), lfD = rgb(30, 88, 36);
        c.fillEllipse(7.5, 9, 7, 6, OUT);
        c.fillEllipse(7.5, 9, 6, 5, lf);
        c.fillEllipse(7.5, 6.5, 5, 3.4, OUT);
        c.fillEllipse(7.5, 6.5, 4.2, 2.6, lf);
        c.blendEllipse(5.5, 5.8, 2.4, 1.8, lfL, 255);
        c.blendEllipse(9.5, 8.5, 2.6, 2, lfL, 160);
        c.blendEllipse(7.5, 12, 4.6, 2, lfD, 200);
        Random rng = new Random(11);
        for (int i = 0; i < 9; i++)
            c.set(3 + rng.nextInt(10), 5 + rng.nextInt(8), rng.nextBoolean() ? lfL : lfD);
        int soil = rgb(140, 104, 62);
        c.fillEllipse(17 + 7.5, 12, 5, 2.4, rgb(84, 60, 34));
        c.fillEllipse(17 + 7.5, 11.4, 4, 1.8, soil);
        c.set(17 + 4, 8, lf); c.set(17 + 10, 9, lfD); c.set(17 + 7, 7, lfL);
        c.set(17 + 12, 12, lf); c.set(17 + 3, 12, lfD);
        // Bush.java crops 16x16 cells at x0 and x17, so this sheet stays 1:1
        polishSprite(c);
        save(c.toImage(1), "src/images/items.png");
    }

    // --------------------------------------------------------- scene painters

    static final int GRASS_BASE = rgb(92, 170, 84);
    static final int GRASS_DK = rgb(64, 138, 70);
    static final int GRASS_LT = rgb(126, 200, 96);
    static final int GRASS_TUFT = rgb(46, 112, 58);

    static void grass(Canvas c, int x, int y, int w, int h, Random rng) {
        // large soft meadow patches from value noise, with a finer octave on
        // top, instead of per-pixel speckle - reads as modern painted ground
        long seed = rng.nextLong();
        for (int yy = y; yy < y + h; yy++)
            for (int xx = x; xx < x + w; xx++) {
                double n = vnoise(xx, yy, 28, seed) * 0.62 + vnoise(xx, yy, 9, seed ^ 0x51) * 0.38;
                int col = lerpCol(GRASS_DK, GRASS_LT, n);
                if (rng.nextDouble() < 0.025) col = lerpCol(col, GRASS_TUFT, 0.6);
                c.set(xx, yy, col);
            }
        for (int gy = y; gy < y + h; gy += 9)
            for (int gx = x + ((gy / 9) % 2) * 5; gx < x + w; gx += 11) {
                if (rng.nextDouble() < 0.5) {
                    int tx = gx + rng.nextInt(4), ty = gy + rng.nextInt(4);
                    c.set(tx, ty, GRASS_TUFT);
                    c.set(tx + 2, ty, GRASS_TUFT);
                    c.set(tx + 1, ty + 1, GRASS_TUFT);
                    c.set(tx + 1, ty - 1, rgb(152, 216, 110));
                }
            }
    }

    /** ALttP-style tall grass patch: dense blade rows you could "hide" in. */
    static void tallGrass(Canvas c, int x, int y, int w, int h, Random rng) {
        int base = rgb(66, 128, 54), blade = rgb(46, 100, 42), tip = rgb(96, 160, 72);
        c.fillRect(x, y, w, h, base);
        for (int yy = y; yy < y + h; yy += 4)
            for (int xx = x + (yy / 4 % 2) * 2; xx < x + w - 1; xx += 4) {
                int bx = xx + rng.nextInt(2);
                c.set(bx, yy + 2, blade);
                c.set(bx + 1, yy + 2, blade);
                c.set(bx, yy + 1, blade);
                c.set(bx + 1, yy + 1, tip);
                c.set(bx, yy, tip);
            }
        // soft edge
        for (int xx = x; xx < x + w; xx++) { c.blend(xx, y, GRASS_BASE, 120); c.blend(xx, y + h - 1, GRASS_BASE, 120); }
        for (int yy = y; yy < y + h; yy++) { c.blend(x, yy, GRASS_BASE, 120); c.blend(x + w - 1, yy, GRASS_BASE, 120); }
    }

    static void flower(Canvas c, int x, int y, int kind) {
        int petal = kind == 0 ? WHITE : kind == 1 ? rgb(240, 200, 90) : rgb(228, 120, 150);
        int center = kind == 0 ? rgb(240, 200, 90) : kind == 1 ? rgb(200, 120, 40) : rgb(250, 240, 200);
        c.set(x, y - 1, petal);
        c.set(x, y + 1, petal);
        c.set(x - 1, y, petal);
        c.set(x + 1, y, petal);
        c.set(x, y, center);
        c.set(x - 1, y + 2, GRASS_TUFT);
        c.set(x + 1, y + 2, GRASS_TUFT);
    }

    static final int PATH_BASE = rgb(206, 172, 118);
    static final int PATH_DK = rgb(180, 144, 94);
    static final int PATH_LT = rgb(226, 194, 140);
    static final int PATH_RIM = rgb(128, 100, 64);

    static void path(Canvas c, int x, int y, int w, int h, Random rng, boolean rimTop, boolean rimBottom, boolean rimLeft, boolean rimRight) {
        long seed = rng.nextLong();
        for (int yy = y; yy < y + h; yy++)
            for (int xx = x; xx < x + w; xx++) {
                double n = vnoise(xx, yy, 16, seed) * 0.7 + vnoise(xx, yy, 5, seed ^ 0x33) * 0.3;
                c.set(xx, yy, lerpCol(PATH_DK, PATH_LT, n));
            }
        for (int i = 0; i < w * h / 150; i++) {
            int px = x + rng.nextInt(Math.max(1, w - 2)), py = y + rng.nextInt(Math.max(1, h - 2));
            c.set(px, py, PATH_DK);
            c.set(px + 1, py, rgb(156, 122, 76));
            c.set(px, py - 1, PATH_LT);
        }
        if (rimLeft) rimV(c, x, y, h, rng);
        if (rimRight) rimV(c, x + w - 1, y, h, rng);
        if (rimTop) rimH(c, x, y, w, rng);
        if (rimBottom) rimH(c, x, y + h - 1, w, rng);
    }

    static void rimV(Canvas c, int x, int y, int h, Random rng) {
        for (int yy = y; yy < y + h; yy++) {
            c.set(x, yy, PATH_RIM);
            if (rng.nextDouble() < 0.35) c.set(x + (rng.nextBoolean() ? 1 : -1), yy, rng.nextBoolean() ? PATH_DK : GRASS_DK);
        }
    }

    static void rimH(Canvas c, int x, int y, int w, Random rng) {
        for (int xx = x; xx < x + w; xx++) {
            c.set(xx, y, PATH_RIM);
            if (rng.nextDouble() < 0.35) c.set(xx, y + (rng.nextBoolean() ? 1 : -1), rng.nextBoolean() ? PATH_DK : GRASS_DK);
        }
    }

    static void water(Canvas c, int x, int y, int w, int h, Random rng) {
        int deep = rgb(28, 66, 152), mid = rgb(46, 98, 198), lite = rgb(122, 176, 240), foam = rgb(230, 244, 252);
        long seed = rng.nextLong();
        // soft depth patches instead of speckle, then ripple bands + sparkles
        for (int yy = y; yy < y + h; yy++)
            for (int xx = x; xx < x + w; xx++) {
                double n = vnoise(xx, yy, 18, seed);
                c.set(xx, yy, lerpCol(deep, mid, 0.3 + n * 0.6));
            }
        for (int gy = y + 2; gy < y + h - 2; gy += 5)
            for (int gx = x + ((gy / 5) % 2) * 4; gx < x + w - 4; gx += 8) {
                if (rng.nextDouble() < 0.7) {
                    int wy = gy + rng.nextInt(2);
                    c.blend(gx, wy, lite, 190);
                    c.blend(gx + 1, wy, lite, 235);
                    c.blend(gx + 2, wy, lite, 190);
                    c.blend(gx + 3, wy + 1, lite, 130);
                }
            }
        for (int i = 0; i < w * h / 300; i++) c.set(x + rng.nextInt(w), y + rng.nextInt(h), foam);
        for (int yy = y; yy < y + h; yy++) {
            if (x + w < c.w) { if (rng.nextDouble() < 0.85) c.set(x + w - 1, yy, foam); c.blend(x + w - 2, yy, lite, 170); }
            if (x > 0) { if (rng.nextDouble() < 0.85) c.set(x, yy, foam); c.blend(x + 1, yy, lite, 170); }
        }
    }

    /** Small pond with a dark bank ring. */
    static void pond(Canvas c, int x, int y, int w, int h, Random rng) {
        int deep = rgb(28, 66, 152), mid = rgb(46, 98, 198), lite = rgb(122, 176, 240);
        double cx = x + w / 2.0, cy = y + h / 2.0, rx = w / 2.0, ry = h / 2.0;
        c.fillEllipse(cx, cy, rx + 1.5, ry + 1.5, rgb(88, 70, 44));
        c.fillEllipse(cx, cy, rx, ry, mid);
        c.blendEllipse(cx + rx * 0.2, cy + ry * 0.25, rx * 0.5, ry * 0.45, deep, 170);
        // sky reflection on the near bank side
        c.blendEllipse(cx - rx * 0.3, cy - ry * 0.3, rx * 0.4, ry * 0.32, lite, 70);
        for (int gy = y + 3; gy < y + h - 2; gy += 5)
            for (int gx = x + 3 + (gy % 2) * 3; gx < x + w - 5; gx += 8)
                if (Math.pow((gx - cx) / rx, 2) + Math.pow((gy - cy) / ry, 2) < 0.7 && rng.nextBoolean()) {
                    c.blend(gx, gy, lite, 210);
                    c.blend(gx + 1, gy, lite, 235);
                    c.blend(gx + 2, gy, lite, 210);
                }
        c.set((int) (cx - rx * 0.35), (int) (cy - ry * 0.35), rgb(230, 244, 252));
    }

    static void castleWall(Canvas c, int x, int y, int w, int h, Random rng) {
        int stone = rgb(154, 154, 168), mortar = rgb(112, 112, 128), hi = rgb(186, 186, 200), dk = rgb(126, 126, 142);
        int behind = rgb(24, 26, 40);
        int crenH = 6;
        for (int xx = x; xx < x + w; xx++)
            for (int yy = y; yy < y + crenH; yy++) {
                boolean merlon = ((xx - x) / 7) % 2 == 0;
                c.set(xx, yy, merlon ? (yy == y ? hi : stone) : (yy < y + 3 ? behind : (yy == y + 3 ? hi : stone)));
            }
        for (int yy = y + crenH; yy < y + h; yy++)
            for (int xx = x; xx < x + w; xx++) {
                int row = (yy - y - crenH);
                boolean mortarRow = row % 5 == 4;
                int off = ((row / 5) % 2) * 5;
                boolean mortarCol = ((xx - x + off) % 10) == 9;
                int col;
                if (mortarRow || mortarCol) col = mortar;
                else if (row % 5 == 0) col = hi;
                else if (rng.nextDouble() < 0.05) col = dk;
                else col = stone;
                c.set(xx, yy, col);
            }
        for (int i = 0; i < w * h / 90; i++) {
            int mx = x + rng.nextInt(w), my = y + crenH + rng.nextInt(Math.max(1, h - crenH));
            c.set(mx, my, rgb(90, 132, 74));
            if (rng.nextBoolean()) c.set(mx + 1, my, rgb(70, 110, 60));
        }
        for (int xx = x; xx < x + w; xx++) {
            c.blend(xx, y + h - 1, 0x000000, 120);
            c.blend(xx, y + h - 2, 0x000000, 70);
        }
    }

    /** Closed castle gate (portcullis) drawn into a wall span. */
    static void gate(Canvas c, int x, int y, int w, int h) {
        int arch = rgb(96, 96, 112), inner = rgb(16, 16, 26), bar = rgb(120, 100, 60), barD = rgb(84, 68, 38);
        c.fillRect(x, y, w, h, arch);
        c.fillRect(x + 2, y + 3, w - 4, h - 3, inner);
        c.fillEllipse(x + w / 2.0 - 0.5, y + 3, w / 2.0 - 1, 4, inner);
        for (int xx = x + 4; xx < x + w - 3; xx += 4)
            for (int yy = y + 3; yy < y + h; yy++) c.set(xx, yy, (yy % 4 == 0) ? barD : bar);
        for (int yy = y + 5; yy < y + h; yy += 4)
            for (int xx = x + 2; xx < x + w - 2; xx++) c.set(xx, yy, barD);
    }

    static void tree(Canvas c, int cx, int cy, Random rng) {
        int olD = rgb(16, 52, 34);
        int leafD = rgb(28, 96, 54), leaf = rgb(44, 128, 62), leafL = rgb(80, 166, 80), leafXL = rgb(118, 198, 98);
        // softer two-step ground shadow anchors the tree in the scene
        c.blendEllipse(cx, cy + 13, 13, 4, 0x000000, 55);
        c.blendEllipse(cx, cy + 13, 10, 3, 0x000000, 55);
        c.fillRect(cx - 3, cy + 7, 6, 8, OUT);
        c.fillRect(cx - 2, cy + 8, 4, 7, rgb(116, 74, 38));
        c.fillRect(cx - 2, cy + 8, 1, 7, rgb(148, 100, 52));
        c.fillRect(cx + 1, cy + 8, 1, 7, rgb(84, 52, 26));
        c.fillEllipse(cx, cy, 14, 12, olD);
        c.fillEllipse(cx, cy, 12.8, 10.8, leafD);
        c.fillEllipse(cx - 1, cy - 1.5, 11, 9, leaf);
        c.fillEllipse(cx - 2.5, cy - 3, 8, 6.2, leafL);
        c.fillEllipse(cx - 4, cy - 4.5, 4.8, 3.4, leafXL);
        for (int i = 0; i < 22; i++) {
            double a = rng.nextDouble() * Math.PI * 2, d = rng.nextDouble();
            int lx = (int) (cx + Math.cos(a) * 11.5 * d), ly = (int) (cy + Math.sin(a) * 9.5 * d);
            int col = d > 0.72 ? leafD : (rng.nextBoolean() ? leafL : leaf);
            c.set(lx, ly, col);
            c.set(lx + 1, ly, col);
        }
        // dappled sun catching the top-left of the canopy
        for (int i = 0; i < 10; i++) {
            double a = rng.nextDouble() * Math.PI, d = rng.nextDouble();
            int lx = (int) (cx - 3 - Math.cos(a) * 6 * d), ly = (int) (cy - 3.5 - Math.sin(a) * 4 * d);
            c.set(lx, ly, rgb(150, 220, 116));
        }
        // cool ambient shade on the lower-right mass
        c.blendEllipse(cx + 2.5, cy + 5, 9, 4.2, rgb(12, 48, 62), 95);
    }

    static void torch(Canvas c, int x, int y) {
        c.glow(x, y - 2, 17, rgb(255, 190, 90), 115);
        c.fillRect(x - 1, y, 2, 6, rgb(70, 46, 26));
        c.fillRect(x - 2, y, 4, 1, rgb(96, 66, 36));
        c.set(x - 1, y - 5, rgb(216, 70, 30));
        c.fillRect(x - 1, y - 4, 2, 2, rgb(248, 148, 40));
        c.fillRect(x - 1, y - 2, 2, 2, rgb(255, 224, 110));
        c.set(x, y - 6, rgb(216, 70, 30));
    }

    static void rockField(Canvas c, int x, int y, int w, int h, Random rng) {
        int base = rgb(96, 86, 78), dk = rgb(78, 70, 64), lt = rgb(116, 106, 96);
        for (int yy = y; yy < y + h; yy++)
            for (int xx = x; xx < x + w; xx++) {
                double n = rng.nextDouble();
                c.set(xx, yy, n < 0.12 ? dk : n < 0.2 ? lt : base);
            }
        for (int i = 0; i < w * h / 240; i++) {
            int bx = x + rng.nextInt(w), by = y + rng.nextInt(h);
            double r = 2.5 + rng.nextDouble() * 3;
            c.fillEllipse(bx, by, r + 1, r * 0.85 + 1, rgb(52, 46, 42));
            c.fillEllipse(bx, by, r, r * 0.85, rgb(118, 106, 96));
            c.blendEllipse(bx - r * 0.3, by - r * 0.3, r * 0.5, r * 0.4, rgb(150, 138, 124), 220);
        }
    }

    static void sand(Canvas c, int x, int y, int w, int h, Random rng) {
        int base = rgb(202, 172, 116), dk = rgb(180, 148, 94), lt = rgb(218, 190, 134);
        for (int yy = y; yy < y + h; yy++)
            for (int xx = x; xx < x + w; xx++) {
                double n = rng.nextDouble();
                c.set(xx, yy, n < 0.1 ? dk : n < 0.16 ? lt : base);
            }
        for (int i = 0; i < w * h / 280; i++) {
            int px = x + 2 + rng.nextInt(Math.max(1, w - 4)), py = y + 2 + rng.nextInt(Math.max(1, h - 4));
            c.set(px, py, rgb(110, 96, 80));
            c.set(px + 1, py, rgb(130, 114, 94));
            c.set(px, py + 1, rgb(90, 78, 66));
        }
    }

    static void dungeonFloor(Canvas c, int x, int y, int w, int h, Random rng) {
        int slab = rgb(106, 104, 150), grout = rgb(66, 64, 98), hi = rgb(134, 132, 180), lo = rgb(86, 84, 124);
        for (int yy = y; yy < y + h; yy++)
            for (int xx = x; xx < x + w; xx++) {
                int lx = (xx - x) % 10, ly = (yy - y) % 10;
                int col;
                if (lx == 9 || ly == 9) col = grout;
                else if (lx == 0 || ly == 0) col = hi;
                else if (lx == 8 || ly == 8) col = lo;
                else col = slab;
                c.set(xx, yy, col);
            }
        for (int i = 0; i < (w / 10) * (h / 10) / 7; i++) {
            int sx = x + rng.nextInt(Math.max(1, w / 10)) * 10, sy = y + rng.nextInt(Math.max(1, h / 10)) * 10;
            for (int yy = sy + 1; yy < sy + 8 && yy < y + h; yy++)
                for (int xx = sx + 1; xx < sx + 8 && xx < x + w; xx++)
                    c.blend(xx, yy, 0x1A1630, 60);
            int cx0 = sx + 2 + rng.nextInt(4), cy0 = sy + 2;
            for (int s = 0; s < 5; s++) { c.set(cx0, cy0 + s, rgb(58, 54, 82)); cx0 += rng.nextInt(3) - 1; }
        }
    }

    static void dungeonTrim(Canvas c, int x, int y, int w, int h) {
        int gold = rgb(190, 158, 84), goldD = rgb(130, 104, 52);
        for (int xx = x; xx < x + w; xx++) {
            c.set(xx, y, gold); c.set(xx, y + 1, goldD);
            c.set(xx, y + h - 1, gold); c.set(xx, y + h - 2, goldD);
        }
        for (int yy = y; yy < y + h; yy++) {
            c.set(x, yy, gold); c.set(x + 1, yy, goldD);
            c.set(x + w - 1, yy, gold); c.set(x + w - 2, yy, goldD);
        }
        int s = 6;
        int block = rgb(88, 82, 122);
        c.fillRect(x, y, s, s, block);
        c.fillRect(x + w - s, y, s, s, block);
        c.fillRect(x, y + h - s, s, s, block);
        c.fillRect(x + w - s, y + h - s, s, s, block);
    }

    /** Square dungeon pillar with a lit brazier on top. */
    static void pillar(Canvas c, int x, int y, int s) {
        int stone = rgb(128, 122, 160), hi = rgb(156, 150, 190), dk = rgb(92, 86, 122);
        c.fillRect(x - 1, y - 1, s + 2, s + 2, rgb(40, 36, 64));
        c.fillRect(x, y, s, s, stone);
        c.fillRect(x, y, s, 2, hi);
        c.fillRect(x, y + s - 3, s, 3, dk);
        c.fillRect(x + 2, y + 2, s - 4, s - 6, rgb(112, 106, 144));
        torch(c, x + s / 2, y + s / 2 + 2);
    }

    static void ring(Canvas c, double cx, double cy, double r, int rgb, int alpha) {
        for (double a = 0; a < Math.PI * 2; a += 0.006) {
            c.blend((int) Math.round(cx + Math.cos(a) * r), (int) Math.round(cy + Math.sin(a) * r), rgb, alpha);
        }
    }

    // ------------------------------------------------------- house (exterior)

    static void drawHouse(Canvas c, int x, int y, int w, int h, Random rng) {
        int roof = rgb(178, 58, 46), roofD = rgb(140, 40, 34), roofL = rgb(210, 92, 62);
        int wall = rgb(210, 172, 108), wallD = rgb(176, 136, 76), seam = rgb(150, 112, 60);
        int roofH = (int) (h * 0.42);
        for (int xx = x - 2; xx < x + w + 2; xx++) { c.blend(xx, y + h, 0x000000, 90); c.blend(xx, y + h + 1, 0x000000, 50); }
        c.fillRect(x, y + roofH, w, h - roofH, wall);
        for (int xx = x; xx < x + w; xx += 8)
            for (int yy = y + roofH; yy < y + h; yy++) c.set(xx, yy, seam);
        for (int yy = y + roofH; yy < y + h; yy++)
            for (int xx = x; xx < x + w; xx++)
                if (rng.nextDouble() < 0.04) c.set(xx, yy, wallD);
        for (int xx = x; xx < x + w; xx++) { c.set(xx, y + h - 1, rgb(120, 90, 50)); c.set(xx, y + h - 2, wallD); }
        for (int yy = 0; yy < roofH; yy++) {
            double t = yy / (double) roofH;
            int inset = (int) ((1 - t) * (w * 0.34));
            int rx = x - 4 + inset, rw = w + 8 - inset * 2;
            for (int xx = rx; xx < rx + rw; xx++) {
                int col = (yy % 5 == 4) ? roofD : (yy % 5 == 0 ? roofL : roof);
                if (xx == rx || xx == rx + rw - 1) col = roofD;
                c.set(xx, y + yy, col);
            }
        }
        for (int xx = x + (int) (w * 0.34) - 4; xx <= x + w - (int) (w * 0.34) + 3; xx++) c.set(xx, y, rgb(230, 120, 80));
        for (int xx = x - 4; xx < x + w + 4; xx++) c.set(xx, y + roofH - 1, rgb(90, 26, 22));
        // chimney
        c.fillRect(x + w - 22, y + 4, 10, 12, rgb(110, 106, 118));
        c.fillRect(x + w - 22, y + 4, 10, 2, rgb(140, 136, 148));
        c.blendEllipse(x + w - 17, y - 1, 4, 2.4, rgb(200, 200, 210), 90);
        // door (bottom center) with arch
        int dw = 22, dh = 26, dx = x + w / 2 - dw / 2, dy = y + h - dh;
        c.fillRect(dx - 1, dy - 1, dw + 2, dh + 1, rgb(70, 44, 22));
        c.fillRect(dx, dy, dw, dh, rgb(112, 72, 36));
        for (int xx = dx + 3; xx < dx + dw; xx += 4)
            for (int yy = dy; yy < dy + dh; yy++) c.set(xx, yy, rgb(92, 58, 28));
        c.fillEllipse(dx + dw / 2.0 - 0.5, dy, dw / 2.0 + 1, 5, rgb(70, 44, 22));
        c.fillEllipse(dx + dw / 2.0 - 0.5, dy, dw / 2.0 - 1, 4, rgb(112, 72, 36));
        c.set(dx + dw - 5, dy + dh / 2, GOLD);
        c.set(dx + dw - 5, dy + dh / 2 + 1, rgb(160, 116, 32));
        drawWindow(c, x + 12, y + roofH + 8);
        drawWindow(c, x + w - 30, y + roofH + 8);
    }

    static void drawWindow(Canvas c, int x, int y) {
        c.fillRect(x - 1, y - 1, 18, 15, rgb(120, 84, 44));
        c.fillRect(x, y, 16, 13, rgb(96, 148, 208));
        c.fillRect(x, y, 16, 4, rgb(150, 196, 240));
        for (int yy = y; yy < y + 13; yy++) c.set(x + 8, yy, rgb(120, 84, 44));
        for (int xx = x; xx < x + 16; xx++) c.set(xx, y + 6, rgb(120, 84, 44));
        c.set(x + 2, y + 1, WHITE);
        c.set(x + 3, y + 2, WHITE);
    }

    // ------------------------------------------------------ interior painters

    static void plankFloor(Canvas c, int x, int y, int w, int h, Random rng) {
        int lt = rgb(212, 162, 108), dkn = rgb(172, 124, 76), seam = rgb(140, 98, 58);
        long seed = rng.nextLong();
        for (int yy = y; yy < y + h; yy++)
            for (int xx = x; xx < x + w; xx++) {
                double n = vnoise(xx, yy, 14, seed) * 0.7 + rng.nextDouble() * 0.3;
                c.set(xx, yy, lerpCol(dkn, lt, 0.2 + n * 0.6));
            }
        for (int yy = y; yy < y + h; yy++) {
            if ((yy - y) % 9 == 8) for (int xx = x; xx < x + w; xx++) c.set(xx, yy, seam);
        }
        // staggered plank joints + knots
        for (int row = 0; row * 9 < h; row++) {
            int py = y + row * 9;
            for (int jx = x + (row % 2) * 13; jx < x + w; jx += 26) {
                for (int yy = py; yy < Math.min(py + 8, y + h); yy++) c.set(jx, yy, seam);
            }
            if (rng.nextDouble() < 0.7) {
                int kx = x + 4 + rng.nextInt(Math.max(1, w - 8)), ky = py + 2 + rng.nextInt(5);
                if (ky < y + h) { c.set(kx, ky, seam); c.set(kx + 1, ky, dkn); }
            }
        }
    }

    /** Interior stone wall band with block seams and an inward highlight. */
    static void wallBand(Canvas c, int x, int y, int w, int h, boolean horizontal, Random rng) {
        int stone = rgb(104, 96, 118), mortar = rgb(74, 68, 88), hi = rgb(130, 122, 146);
        for (int yy = y; yy < y + h; yy++)
            for (int xx = x; xx < x + w; xx++) {
                int lx = (xx - x), ly = (yy - y);
                boolean m = horizontal ? (ly % 7 == 6 || ((lx + (ly / 7) * 6) % 12 == 11)) : (lx % 7 == 6 || ((ly + (lx / 7) * 6) % 12 == 11));
                int col = m ? mortar : (rng.nextDouble() < 0.06 ? hi : stone);
                c.set(xx, yy, col);
            }
    }

    static void rug(Canvas c, int x, int y, int w, int h) {
        int border = rgb(188, 150, 70), field = rgb(152, 50, 44), fieldD = rgb(126, 38, 34), motif = rgb(216, 178, 96);
        c.fillRect(x, y, w, h, border);
        c.fillRect(x + 2, y + 2, w - 4, h - 4, field);
        for (int yy = y + 3; yy < y + h - 3; yy++)
            for (int xx = x + 3; xx < x + w - 3; xx++)
                if ((xx + yy) % 7 == 0) c.set(xx, yy, fieldD);
        // central diamond motif
        int cx = x + w / 2, cy = y + h / 2, r = Math.min(w, h) / 3;
        for (int i = 0; i <= r; i++) {
            c.set(cx - i, cy - (r - i), motif); c.set(cx + i, cy - (r - i), motif);
            c.set(cx - i, cy + (r - i), motif); c.set(cx + i, cy + (r - i), motif);
        }
        c.fillRect(cx - 1, cy - 1, 3, 3, motif);
        c.fillRect(x + 1, y + 1, 2, 2, rgb(230, 196, 120));
        c.fillRect(x + w - 3, y + 1, 2, 2, rgb(230, 196, 120));
        c.fillRect(x + 1, y + h - 3, 2, 2, rgb(230, 196, 120));
        c.fillRect(x + w - 3, y + h - 3, 2, 2, rgb(230, 196, 120));
    }

    static void bed(Canvas c, int x, int y, int w, int h) {
        int frame = rgb(112, 72, 36), frameD = rgb(84, 52, 24);
        int sheet = rgb(236, 232, 220), blanket = rgb(70, 130, 78), blanketD = rgb(52, 104, 62);
        c.fillRect(x - 1, y - 1, w + 2, h + 2, OUT);
        c.fillRect(x, y, w, h, frame);
        c.fillRect(x + 2, y + 2, w - 4, h - 4, sheet);
        // pillow
        c.fillRect(x + 4, y + 3, w - 8, 8, rgb(210, 206, 196));
        c.fillRect(x + 5, y + 4, w - 10, 6, WHITE);
        // blanket with fold + stripes
        c.fillRect(x + 2, y + 14, w - 4, h - 16, blanket);
        for (int yy = y + 16; yy < y + h - 2; yy += 5)
            for (int xx = x + 2; xx < x + w - 2; xx++) c.set(xx, yy, blanketD);
        c.fillRect(x + 2, y + 14, w - 4, 2, rgb(96, 160, 104));
        c.fillRect(x, y + h - 3, w, 3, frameD);
    }

    static void table(Canvas c, int x, int y, int w, int h) {
        int wood = rgb(150, 104, 52), woodL = rgb(176, 128, 70), woodD = rgb(112, 74, 36);
        c.fillRect(x - 1, y - 1, w + 2, h + 2, OUT);
        c.fillRect(x, y, w, h, wood);
        c.fillRect(x + 1, y + 1, w - 2, 3, woodL);
        c.fillRect(x, y + h - 4, w, 4, woodD);
        for (int xx = x + 4; xx < x + w - 3; xx += 6)
            for (int yy = y + 4; yy < y + h - 5; yy++) c.set(xx, yy, woodD);
    }

    static void chair(Canvas c, int x, int y) {
        int wood = rgb(136, 92, 44), woodD = rgb(100, 64, 30);
        c.fillRect(x - 1, y - 1, 12, 18, OUT);
        c.fillRect(x, y, 10, 16, wood);
        c.fillRect(x, y, 10, 3, woodD);
        c.fillRect(x, y + 12, 10, 4, woodD);
    }

    static void pot(Canvas c, int x, int y) {
        int body = rgb(112, 124, 168), bodyL = rgb(150, 160, 198), bodyD = rgb(80, 90, 128);
        c.fillEllipse(x + 6, y + 9, 7, 7, OUT);
        c.fillEllipse(x + 6, y + 9, 6, 6, body);
        c.blendEllipse(x + 4, y + 7, 2.5, 2.5, bodyL, 230);
        c.blendEllipse(x + 8, y + 11, 3, 3, bodyD, 170);
        c.fillRect(x + 2, y + 1, 9, 3, OUT);
        c.fillRect(x + 3, y + 2, 7, 2, bodyL);
    }

    static void fireplace(Canvas c, int x, int y, int w, int h) {
        int stone = rgb(70, 64, 76), stoneL = rgb(96, 88, 100);
        c.fillRect(x - 3, y - 2, w + 6, h + 4, stone);
        for (int xx = x - 3; xx < x + w + 3; xx += 5)
            for (int yy = y - 2; yy < y + h + 2; yy++) c.set(xx, yy, stoneL);
        c.fillRect(x, y, w, h, rgb(12, 8, 8));
        // fire
        int fx = x + w / 2;
        c.glow(fx, y + h - 2, 16, rgb(255, 180, 80), 120);
        c.fillEllipse(fx, y + h - 2, 6, 3, rgb(216, 70, 30));
        c.fillEllipse(fx, y + h - 3, 4, 3, rgb(248, 148, 40));
        c.fillEllipse(fx, y + h - 3, 2, 2, rgb(255, 224, 110));
        c.fillRect(x + 3, y + h - 1, w - 6, 1, rgb(80, 50, 24)); // logs
    }

    // ------------------------------------------------------------ TMX builder

    static class MapBuilder {
        final String name;
        final String music;
        String cleared;
        final StringBuilder collision = new StringBuilder();
        final StringBuilder exits = new StringBuilder();
        final StringBuilder spawns = new StringBuilder();
        int nextId = 1;

        MapBuilder(String name, String music) {
            this.name = name;
            this.music = music;
        }

        /** Solid rectangle, given in NATIVE scene pixels (x4 to screen). */
        void solid(int nx, int ny, int nw, int nh) {
            collision.append("  <object id=\"").append(nextId++).append("\" x=\"").append(nx * SCALE)
                    .append("\" y=\"").append(ny * SCALE).append("\" width=\"").append(nw * SCALE)
                    .append("\" height=\"").append(nh * SCALE).append("\"/>\n");
        }

        /** Edge exit, screen pixels. */
        void exit(String dir, int x, int y, int w, int h, String target) {
            exits.append("  <object id=\"").append(nextId++).append("\" name=\"").append(dir)
                    .append("\" type=\"exit\" x=\"").append(x).append("\" y=\"").append(y)
                    .append("\" width=\"").append(w).append("\" height=\"").append(h).append("\">\n")
                    .append("   <properties><property name=\"target\" value=\"").append(target).append("\"/></properties>\n")
                    .append("  </object>\n");
        }

        /** Walk-in door (screen px) that teleports to target at spawnX/spawnY. */
        void door(int x, int y, int w, int h, String target, int spawnX, int spawnY) {
            exits.append("  <object id=\"").append(nextId++).append("\" name=\"door\" type=\"door\" x=\"").append(x)
                    .append("\" y=\"").append(y).append("\" width=\"").append(w).append("\" height=\"").append(h).append("\">\n")
                    .append("   <properties>\n")
                    .append("    <property name=\"target\" value=\"").append(target).append("\"/>\n")
                    .append("    <property name=\"spawnX\" value=\"").append(spawnX).append("\"/>\n")
                    .append("    <property name=\"spawnY\" value=\"").append(spawnY).append("\"/>\n")
                    .append("   </properties>\n")
                    .append("  </object>\n");
        }

        void spawn(String type, String propName, String propValue, int x, int y, int w, int h) {
            spawns.append("  <object id=\"").append(nextId++).append("\" type=\"").append(type)
                    .append("\" x=\"").append(x).append("\" y=\"").append(y)
                    .append("\" width=\"").append(w).append("\" height=\"").append(h).append("\"");
            if (propName == null) {
                spawns.append("/>\n");
            } else {
                spawns.append(">\n   <properties><property name=\"").append(propName)
                        .append("\" value=\"").append(propValue).append("\"/></properties>\n  </object>\n");
            }
        }

        void playerStart(int x, int y) { spawn("player_start", null, null, x, y, 78, 78); }
        void enemy(String type, int x, int y, int size) { spawn("enemy", "enemyType", type, x, y, size, size); }
        void pickup(String type, int x, int y) { spawn("pickup", "pickupType", type, x, y, 45, 45); }
        void bush(int x, int y) { spawn("bush", null, null, x, y, 40, 40); }
        void chest(int x, int y) { spawn("chest", null, null, x, y, 48, 48); }

        void write() throws Exception {
            StringBuilder csv = new StringBuilder();
            for (int i = 1; i <= 576; i++) {
                csv.append(i);
                if (i < 576) csv.append(',');
                if (i % 32 == 0) csv.append('\n');
            }
            StringBuilder sb = new StringBuilder();
            sb.append("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n");
            sb.append("<map version=\"1.10\" orientation=\"orthogonal\" renderorder=\"right-down\" width=\"32\" height=\"18\" tilewidth=\"60\" tileheight=\"60\" infinite=\"0\" nextlayerid=\"5\" nextobjectid=\"1000\">\n");
            sb.append(" <properties>\n  <property name=\"music\" value=\"").append(music).append("\"/>\n");
            if (cleared != null) sb.append("  <property name=\"clearedTileset\" value=\"").append(cleared).append("\"/>\n");
            sb.append(" </properties>\n");
            sb.append(" <tileset firstgid=\"1\" name=\"").append(name).append("\" tilewidth=\"60\" tileheight=\"60\" tilecount=\"576\" columns=\"32\">\n");
            sb.append("  <image source=\"../tilesets/").append(name).append(".png\" width=\"1920\" height=\"1080\"/>\n");
            sb.append(" </tileset>\n");
            sb.append(" <layer id=\"1\" name=\"ground\" width=\"32\" height=\"18\">\n  <data encoding=\"csv\">\n");
            sb.append(csv).append("\n  </data>\n </layer>\n");
            sb.append(" <objectgroup id=\"2\" name=\"collision\">\n").append(collision).append(" </objectgroup>\n");
            sb.append(" <objectgroup id=\"3\" name=\"exits\">\n").append(exits).append(" </objectgroup>\n");
            sb.append(" <objectgroup id=\"4\" name=\"spawns\">\n").append(spawns).append(" </objectgroup>\n");
            sb.append("</map>\n");
            File f = new File("src/maps/" + name + ".tmx");
            try (PrintWriter pw = new PrintWriter(f, "UTF-8")) {
                pw.print(sb);
            }
            System.out.println("wrote " + f.getPath());
        }
    }

    /** Border of trees around the scene with collision, leaving exit gaps.
     *  Gap arrays are {from, to} in native px, or null for no gap on that side. */
    static void treeBorder(Canvas c, MapBuilder m, Random rng, int thick, int[] gapTop, int[] gapBottom, int[] gapLeft, int[] gapRight) {
        List<int[]> trees = new ArrayList<>();
        for (int tx = 6; tx < NW + 12; tx += 25) {
            if (gapTop == null || tx + 14 < gapTop[0] || tx - 14 > gapTop[1]) {
                trees.add(new int[]{tx, 8 + rng.nextInt(5)});
                trees.add(new int[]{tx + 12, 24 + rng.nextInt(5)});
            }
            if (gapBottom == null || tx + 14 < gapBottom[0] || tx - 14 > gapBottom[1]) {
                trees.add(new int[]{tx + 12, NH - 26 + rng.nextInt(5)});
                trees.add(new int[]{tx, NH - 9 + rng.nextInt(5)});
            }
        }
        for (int ty = 34; ty < NH - 32; ty += 24) {
            if (gapLeft == null || ty + 14 < gapLeft[0] || ty - 14 > gapLeft[1]) {
                trees.add(new int[]{9 + rng.nextInt(6), ty});
                trees.add(new int[]{26 + rng.nextInt(6), ty + 12});
            }
            if (gapRight == null || ty + 14 < gapRight[0] || ty - 14 > gapRight[1]) {
                trees.add(new int[]{NW - 12 + rng.nextInt(6), ty});
                trees.add(new int[]{NW - 30 + rng.nextInt(6), ty + 12});
            }
        }
        trees.sort((a, b) -> Integer.compare(a[1], b[1]));
        for (int[] t : trees) tree(c, t[0], t[1], rng);

        // collision strips (split around gaps)
        if (gapTop == null) m.solid(0, 0, NW, thick);
        else { m.solid(0, 0, gapTop[0], thick); m.solid(gapTop[1], 0, NW - gapTop[1], thick); }
        if (gapBottom == null) m.solid(0, NH - thick, NW, thick);
        else { m.solid(0, NH - thick, gapBottom[0], thick); m.solid(gapBottom[1], NH - thick, NW - gapBottom[1], thick); }
        if (gapLeft == null) m.solid(0, thick, thick, NH - 2 * thick);
        else { m.solid(0, thick, thick, gapLeft[0] - thick); m.solid(0, gapLeft[1], thick, NH - thick - gapLeft[1]); }
        if (gapRight == null) m.solid(NW - thick, thick, thick, NH - 2 * thick);
        else { m.solid(NW - thick, thick, thick, gapRight[0] - thick); m.solid(NW - thick, gapRight[1], thick, NH - thick - gapRight[1]); }
    }

    static void fillTrees(List<int[]> out, int x, int y, int w, int h, Random rng) {
        for (int ty = y + 11; ty < y + h - 3; ty += 23)
            for (int tx = x + 12 + (((ty - y) / 23) % 2) * 12; tx < x + w - 7; tx += 24)
                out.add(new int[]{tx + rng.nextInt(6) - 3, ty + rng.nextInt(6) - 3});
    }

    // ------------------------------------------------------------- the rooms

    /** Link's house interior - the new starting room. */
    static void genHouseInside() throws Exception {
        Random rng = new Random(707);
        Canvas c = new Canvas(NW, NH);
        MapBuilder m = new MapBuilder("house_inside", "cave.mp3");

        int voidC = rgb(14, 10, 12);
        c.fillRect(0, 0, NW, NH, voidC);

        // walls: outer rect (28,16)-(452,254); floor (52,44)-(428,226)
        wallBand(c, 28, 16, 424, 28, true, rng);   // top
        wallBand(c, 28, 226, 424, 28, true, rng);  // bottom
        wallBand(c, 28, 44, 24, 182, false, rng);  // left
        wallBand(c, 428, 44, 24, 182, false, rng); // right
        plankFloor(c, 52, 44, 376, 182, rng);

        // door corridor through the bottom wall + welcome mat
        plankFloor(c, 228, 226, 24, 28, rng);
        rug(c, 226, 230, 28, 18);

        // inner wall edge highlight + shadow cast onto the floor
        for (int xx = 52; xx < 428; xx++) {
            c.set(xx, 43, rgb(140, 132, 156));
            c.blend(xx, 44, 0x000000, 90);
            c.blend(xx, 45, 0x000000, 45);
            if (xx < 228 || xx >= 252) { c.set(xx, 226, rgb(140, 132, 156)); }
        }
        for (int yy = 44; yy < 226; yy++) {
            c.set(51, yy, rgb(140, 132, 156));
            c.blend(52, yy, 0x000000, 60);
            c.set(428, yy, rgb(140, 132, 156));
        }

        // windows on the top wall + light shafts
        for (int wx : new int[]{110, 355}) {
            c.fillRect(wx, 22, 18, 16, rgb(50, 44, 60));
            c.fillRect(wx + 1, 23, 16, 14, rgb(110, 160, 216));
            c.fillRect(wx + 1, 23, 16, 5, rgb(160, 200, 240));
            for (int yy = 23; yy < 37; yy++) c.set(wx + 8, yy, rgb(50, 44, 60));
            for (int xx = wx + 1; xx < wx + 17; xx++) c.set(xx, 29, rgb(50, 44, 60));
            for (int yy = 44; yy < 86; yy++) {
                int spread = (yy - 44) / 4;
                c.blendRect(wx - spread, yy, 18 + spread * 2, 1, rgb(255, 246, 200), Math.max(4, 26 - (yy - 44) / 2));
            }
        }

        fireplace(c, 300, 24, 40, 20);
        rug(c, 196, 118, 88, 56);
        bed(c, 64, 60, 30, 48);
        table(c, 280, 124, 52, 30);
        chair(c, 264, 128);
        chair(c, 336, 128);
        pot(c, 66, 192);
        pot(c, 84, 192);
        pot(c, 102, 192);

        finishScene(c, false);
        save(c.toImage(SCALE), "src/tilesets/house_inside.png");

        // collision: wall bands (with the door gap), void frame, furniture
        m.solid(28, 16, 424, 28);
        m.solid(28, 226, 200, 28);
        m.solid(252, 226, 200, 28);
        m.solid(28, 44, 24, 182);
        m.solid(428, 44, 24, 182);
        m.solid(0, 0, 28, NH);
        m.solid(452, 0, 28, NH);
        m.solid(228, 254, 24, 16);
        m.solid(64, 60, 30, 48);      // bed
        m.solid(278, 122, 56, 34);    // table
        m.solid(264, 126, 12, 18);    // chairs
        m.solid(336, 126, 12, 18);
        m.solid(298, 44, 44, 6);      // fireplace hearth
        m.solid(64, 190, 52, 18);     // pots

        // walk onto the mat -> outside, just below the exterior door
        m.door(912, 936, 96, 56, "link_house", 941, 560);
        m.playerStart(921, 560);
        m.chest(1560, 780);
        m.write();
    }

    /** Link's house exterior - hub connecting hyrule / forest / battle. */
    static void genLinkHouse() throws Exception {
        Random rng = new Random(303);
        Canvas c = new Canvas(NW, NH);
        MapBuilder m = new MapBuilder("link_house", "overworld.mp3");

        grass(c, 0, 0, NW, NH, rng);

        // paths: top exit (x150..195), left exit (y115..175), door -> bottom exit (x200..280)
        path(c, 156, 0, 34, 150, rng, false, false, true, true);
        path(c, 0, 128, 240, 26, rng, true, true, false, false);
        path(c, 228, 127, 34, 143, rng, false, false, true, true);

        // pond in the south-east corner of the yard
        pond(c, 368, 180, 72, 48, rng);

        int[][] fl = {{60, 60}, {105, 90}, {70, 200}, {120, 215}, {265, 40}, {320, 60}, {420, 120}, {380, 150}, {300, 200}, {350, 230}, {45, 165}, {225, 95}};
        for (int i = 0; i < fl.length; i++) flower(c, fl[i][0], fl[i][1], i % 3);
        tallGrass(c, 300, 165, 50, 34, rng);
        tallGrass(c, 60, 95, 40, 26, rng);

        drawHouse(c, 190, 55, 110, 72, rng);

        // yard trees
        tree(c, 335, 92, rng);
        tree(c, 92, 232, rng);

        treeBorder(c, m, rng, 34,
                new int[]{150, 195},   // top gap -> hyrule
                new int[]{200, 280},   // bottom gap -> battle_scene
                new int[]{115, 175},   // left gap -> forest_scene
                null);

        finishScene(c, true);
        save(c.toImage(SCALE), "src/tilesets/link_house.png");

        m.solid(190, 55, 110, 72);   // house
        m.solid(366, 180, 76, 50);   // pond
        m.solid(323, 88, 24, 18);    // yard tree trunks
        m.solid(80, 228, 24, 18);

        m.exit("UP", 600, 0, 180, 60, "hyrule");
        m.exit("LEFT", 0, 460, 60, 240, "forest_scene");
        m.exit("DOWN", 800, 1020, 320, 60, "battle_scene");
        // house door -> interior (spawn just above the interior mat)
        m.door(936, 508, 88, 30, "house_inside", 921, 790);

        m.playerStart(941, 560);
        m.pickup("RUPEE", 300, 700);
        m.pickup("RUPEE", 1500, 700);
        m.pickup("HEART", 500, 880);
        m.bush(1180, 660);
        m.bush(1240, 690);
        m.bush(430, 300);
        m.chest(1320, 620);
        m.write();
    }

    /** Castle approach: wall + gate up top, moat rivers, road south. */
    static void genHyrule() throws Exception {
        Random rng = new Random(101);
        Canvas c = new Canvas(NW, NH);
        MapBuilder m = new MapBuilder("hyrule", "castle.mp3");

        grass(c, 0, 0, NW, NH, rng);
        path(c, 152, 56, 40, NH - 56, rng, false, false, true, true);
        water(c, 0, 56, 26, NH - 56, rng);
        water(c, 454, 56, 26, NH - 56, rng);
        castleWall(c, 0, 0, NW, 56, rng);
        gate(c, 148, 20, 48, 36);

        int[][] fl = {{60, 100}, {100, 150}, {70, 230}, {230, 90}, {250, 170}, {300, 120}, {360, 200}, {410, 100}, {430, 170}, {220, 225}, {320, 235}};
        for (int i = 0; i < fl.length; i++) flower(c, fl[i][0], fl[i][1], i % 3);
        tallGrass(c, 210, 130, 44, 30, rng);
        tallGrass(c, 350, 90, 40, 26, rng);

        List<int[]> trees = new ArrayList<>();
        trees.add(new int[]{70, 110});
        trees.add(new int[]{110, 190});
        trees.add(new int[]{265, 120});
        trees.add(new int[]{350, 160});
        trees.add(new int[]{412, 220});
        trees.add(new int[]{240, 218});
        trees.sort((a, b) -> Integer.compare(a[1], b[1]));
        for (int[] t : trees) tree(c, t[0], t[1], rng);

        // bottom tree border with the gap to link_house (x150..195)
        List<int[]> border = new ArrayList<>();
        for (int tx = 6; tx < NW + 12; tx += 25) {
            if (tx + 14 < 150 || tx - 14 > 195) {
                border.add(new int[]{tx + 12, NH - 24 + rng.nextInt(5)});
                border.add(new int[]{tx, NH - 8 + rng.nextInt(5)});
            }
        }
        border.sort((a, b) -> Integer.compare(a[1], b[1]));
        for (int[] t : border) tree(c, t[0], t[1], rng);

        finishScene(c, true);
        BufferedImage img = c.toImage(SCALE);
        save(img, "src/tilesets/hyrule.png");
        save(img, "src/images/hyrule.png");

        m.solid(0, 0, NW, 56);          // castle wall (gate closed)
        m.solid(0, 56, 26, NH - 56);    // moat west
        m.solid(454, 56, 26, NH - 56);  // moat east
        m.solid(0, NH - 30, 150, 30);   // bottom border
        m.solid(195, NH - 30, NW - 195, 30);

        m.exit("DOWN", 600, 1020, 180, 60, "link_house");
        m.playerStart(700, 800);
        m.enemy("SOLDIER_BLUE", 900, 480, 88);
        m.pickup("RUPEE", 350, 750);
        m.pickup("RUPEE", 1600, 500);
        m.chest(1620, 860);
        m.write();
    }

    /** Deep forest with clearings and cuttable brush. */
    static void genForest() throws Exception {
        Random rng = new Random(202);
        Canvas c = new Canvas(NW, NH);
        MapBuilder m = new MapBuilder("forest_scene", "overworld.mp3");

        grass(c, 0, 0, NW, NH, rng);

        int[][] fl = {{100, 130}, {160, 210}, {200, 250}, {230, 120}, {150, 55}, {310, 200}, {380, 130}, {90, 180}, {260, 60}, {410, 210}};
        for (int i = 0; i < fl.length; i++) flower(c, fl[i][0], fl[i][1], i % 3);
        tallGrass(c, 120, 160, 60, 35, rng);
        tallGrass(c, 290, 130, 60, 40, rng);
        tallGrass(c, 200, 60, 44, 30, rng);

        // interior thickets (solid)
        int[][] clusters = {{70, 45, 110, 75}, {200, 140, 140, 80}, {330, 50, 110, 65}};
        List<int[]> trees = new ArrayList<>();
        for (int[] cl : clusters) fillTrees(trees, cl[0], cl[1], cl[2], cl[3], rng);
        trees.sort((a, b) -> Integer.compare(a[1], b[1]));
        for (int[] t : trees) tree(c, t[0], t[1], rng);

        treeBorder(c, m, rng, 34, null, null, null, new int[]{115, 175});

        finishScene(c, true);
        save(c.toImage(SCALE), "src/tilesets/forest_scene.png");

        for (int[] cl : clusters) m.solid(cl[0], cl[1], cl[2], cl[3]);
        m.exit("RIGHT", 1860, 460, 60, 240, "link_house");
        m.playerStart(1700, 570);
        m.enemy("SOLDIER_BLUE", 860, 560, 88);
        m.enemy("SOLDIER_BLUE", 1360, 820, 88);
        m.pickup("RUPEE", 960, 860);
        m.pickup("BOMB_AMMO", 1500, 760);
        m.bush(700, 760);
        m.bush(760, 780);
        m.bush(1160, 320);
        m.chest(1010, 410);
        m.write();
    }

    /** Tree-ringed battle arena between link_house and the hidden path. */
    static void genBattleScene(boolean cleared) throws Exception {
        Random rng = new Random(404);
        Canvas c = new Canvas(NW, NH);
        MapBuilder m = new MapBuilder("battle_scene", "overworld.mp3");
        m.cleared = "battle_scene_cleared.png";

        grass(c, 0, 0, NW, NH, rng);

        // trampled arena circle in the middle
        int dirt = rgb(178, 146, 96), dirtD = rgb(158, 126, 80);
        double acx = 240, acy = 138;
        for (int yy = 80; yy < 200; yy++)
            for (int xx = 150; xx < 332; xx++) {
                double d = Math.pow((xx - acx) / 86.0, 2) + Math.pow((yy - acy) / 56.0, 2);
                if (d < 1.0) {
                    double n = rng.nextDouble();
                    if (d > 0.82 && n < 0.55) continue; // ragged edge
                    c.set(xx, yy, n < 0.14 ? dirtD : dirt);
                }
            }

        if (cleared) {
            int[][] fl = {{190, 110}, {240, 95}, {290, 120}, {200, 160}, {265, 170}, {230, 140}, {130, 90}, {350, 100}, {140, 200}, {340, 195}, {240, 200}, {100, 140}};
            for (int i = 0; i < fl.length; i++) flower(c, fl[i][0], fl[i][1], i % 3);
        } else {
            int[][] fl = {{110, 90}, {370, 110}, {120, 205}, {360, 210}};
            for (int i = 0; i < fl.length; i++) flower(c, fl[i][0], fl[i][1], i % 3);
        }

        treeBorder(c, m, rng, 36, new int[]{200, 280}, new int[]{205, 265}, null, null);

        finishScene(c, true);
        save(c.toImage(SCALE), "src/tilesets/" + (cleared ? "battle_scene_cleared.png" : "battle_scene.png"));
        if (cleared) return; // TMX only written once, from the base variant

        m.exit("UP", 800, 0, 320, 60, "link_house");
        m.exit("DOWN", 820, 1020, 240, 60, "hiddenpath");
        m.playerStart(930, 180);
        m.enemy("SOLDIER_BLUE", 700, 400, 88);
        m.enemy("SOLDIER_BLUE", 1160, 400, 88);
        m.enemy("SOLDIER_WHITE", 930, 620, 88);
        m.enemy("ARMOS", 930, 330, 100);
        m.pickup("RUPEE", 400, 850);
        m.pickup("RUPEE", 1500, 850);
        m.chest(430, 820);
        m.write();
    }

    /** Torch-lit cave passage down to the dungeon. */
    static void genHiddenPath() throws Exception {
        Random rng = new Random(505);
        Canvas c = new Canvas(NW, NH);
        MapBuilder m = new MapBuilder("hiddenpath", "cave.mp3");

        int voidC = rgb(24, 18, 14);
        c.fillRect(0, 0, NW, NH, voidC);
        rockField(c, 14, 14, NW - 28, NH - 28, rng);

        // sand: top corridor -> central chamber -> bottom corridor
        sand(c, 205, 0, 60, 88, rng);
        sand(c, 105, 88, 270, 112, rng);
        sand(c, 100, 200, 45, 70, rng);

        // dark rims where sand meets rock
        int rim = rgb(70, 56, 44);
        for (int yy = 0; yy < 88; yy++) { c.set(204, yy, rim); c.set(265, yy, rim); }
        for (int yy = 88; yy < 200; yy++) { c.set(104, yy, rim); c.set(375, yy, rim); }
        for (int yy = 200; yy < NH; yy++) { c.set(99, yy, rim); c.set(145, yy, rim); }
        for (int xx = 105; xx < 205; xx++) c.set(xx, 88, rim);
        for (int xx = 265; xx < 375; xx++) c.set(xx, 88, rim);
        for (int xx = 105; xx < 100; xx++) c.set(xx, 200, rim);
        for (int xx = 145; xx < 375; xx++) c.set(xx, 199, rim);

        torch(c, 120, 104); torch(c, 360, 104);
        torch(c, 120, 188); torch(c, 360, 188);
        torch(c, 232, 60); torch(c, 122, 235);

        for (int i = 0; i < 16; i++) { // glinting ore veins in the rock
            int ox = rng.nextBoolean() ? 24 + rng.nextInt(75) : 385 + rng.nextInt(70);
            int oy = 24 + rng.nextInt(NH - 48);
            c.set(ox, oy, rgb(140, 200, 230));
            c.set(ox + 1, oy + 1, rgb(90, 150, 190));
        }

        finishScene(c, false);
        save(c.toImage(SCALE), "src/tilesets/hiddenpath.png");

        m.solid(0, 0, 205, 88);
        m.solid(265, 0, 215, 88);
        m.solid(0, 88, 105, 112);
        m.solid(375, 88, 105, 112);
        m.solid(0, 200, 100, 70);
        m.solid(145, 200, 335, 70);

        m.exit("UP", 820, 0, 240, 60, "battle_scene");
        m.exit("DOWN", 400, 1020, 180, 60, "kerker");
        m.playerStart(940, 200);
        m.pickup("RUPEE", 700, 450);
        m.pickup("RUPEE", 1350, 700);
        m.pickup("FAIRY", 960, 500);
        m.chest(1300, 620);
        m.write();
    }

    /** The dungeon: pillared boss room. */
    static void genKerker() throws Exception {
        Random rng = new Random(606);
        Canvas c = new Canvas(NW, NH);
        MapBuilder m = new MapBuilder("kerker", "cave.mp3");

        int voidC = rgb(26, 22, 42);
        c.fillRect(0, 0, NW, NH, voidC);
        dungeonFloor(c, 30, 30, 420, 210, rng);
        dungeonFloor(c, 100, 0, 45, 30, rng); // corridor to the UP exit
        dungeonTrim(c, 30, 30, 420, 210);

        ring(c, 240, 135, 46, rgb(178, 174, 214), 150);
        ring(c, 240, 135, 41, rgb(178, 174, 214), 100);

        pillar(c, 110, 75, 26);
        pillar(c, 344, 75, 26);
        pillar(c, 110, 170, 26);
        pillar(c, 344, 170, 26);

        torch(c, 48, 48); torch(c, NW - 48, 48);
        torch(c, 48, NH - 44); torch(c, NW - 48, NH - 44);

        finishScene(c, false);
        save(c.toImage(SCALE), "src/tilesets/kerker.png");

        m.solid(0, 0, 100, 30);
        m.solid(145, 0, 335, 30);
        m.solid(0, 30, 30, 240);
        m.solid(450, 30, 30, 240);
        m.solid(0, 240, NW, 30);
        m.solid(110, 75, 26, 26);
        m.solid(344, 75, 26, 26);
        m.solid(110, 170, 26, 26);
        m.solid(344, 170, 26, 26);

        m.exit("UP", 400, 0, 180, 60, "hiddenpath");
        m.playerStart(470, 180);
        m.enemy("SOLDIER_WHITE", 700, 720, 88);
        m.enemy("SOLDIER_WHITE", 1250, 680, 88);
        m.enemy("BOSS", 830, 300, 144);
        m.write();
    }

    // ---------------------------------------------------------------- preview

    static void genPreview() throws Exception {
        BufferedImage sheet = ImageIO.read(new File("src/images/player.png"));
        int scale = 4;
        BufferedImage prev = new BufferedImage(sheet.getWidth() * scale, sheet.getHeight() * scale, BufferedImage.TYPE_INT_ARGB);
        java.awt.Graphics2D g = prev.createGraphics();
        g.setColor(new java.awt.Color(70, 70, 90));
        g.fillRect(0, 0, prev.getWidth(), prev.getHeight());
        g.drawImage(sheet, 0, 0, prev.getWidth(), prev.getHeight(), null);
        g.dispose();
        String scratch = System.getenv("ARTGEN_PREVIEW_DIR");
        if (scratch == null) scratch = ".";
        save(prev, scratch + "/preview_player.png");
    }

    public static void main(String[] args) throws Exception {
        genPlayer();
        genSword();
        genBroadsword();
        genSpear();
        genHammer();
        genChest();
        genArrows();
        genBombs();
        genItems();
        genHouseInside();
        genLinkHouse();
        genHyrule();
        genForest();
        genBattleScene(false);
        genBattleScene(true);
        genHiddenPath();
        genKerker();
        genPreview();
        System.out.println("done");
    }
}
