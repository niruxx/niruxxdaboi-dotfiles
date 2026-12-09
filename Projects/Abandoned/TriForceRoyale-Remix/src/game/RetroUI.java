package game;

import java.awt.BasicStroke;
import java.awt.Color;
import java.awt.Font;
import java.awt.FontMetrics;
import java.awt.GradientPaint;
import java.awt.Graphics2D;
import java.awt.Polygon;
import java.awt.RenderingHints;
import java.awt.Stroke;
import java.io.File;

/** Shared drawing helpers for the game's UI: a retro SNES-style pixel font
 *  (Press Start 2P, bundled in src/fonts, SIL OFL licensed) over modern
 *  "glass" surfaces - rounded translucent panels with a gold hairline, soft
 *  drop shadows, and pill highlights for selection. Every menu/HUD surface
 *  in GamePanel is built out of these so the whole game reads as one style. */
public final class RetroUI {
    private RetroUI() {}

    public static final Color BORDER_OUTER = new Color(18, 12, 8);
    public static final Color BORDER_GOLD = new Color(212, 175, 96);
    public static final Color BORDER_GOLD_DARK = new Color(122, 92, 44);
    public static final Color FILL_TOP = new Color(16, 19, 38);
    public static final Color FILL_BOTTOM = new Color(7, 8, 18);
    public static final Color TEXT_NORMAL = new Color(232, 233, 240);
    public static final Color TEXT_SELECTED = new Color(255, 214, 82);
    public static final Color TEXT_DIM = new Color(150, 152, 170);
    public static final Color ACCENT = new Color(255, 202, 58);

    private static final Font PIXEL_BASE = loadPixelFont();

    // Press Start 2P is wide (advance ~= point size per glyph), so these run
    // smaller than the old system-font sizes while filling the same space.
    public static final Font FONT_TITLE = pixel(72f);
    public static final Font FONT_HEADING = pixel(40f);
    public static final Font FONT_MENU = pixel(26f);
    public static final Font FONT_VALUE = pixel(20f);
    public static final Font FONT_BODY = pixel(18f);
    public static final Font FONT_SMALL = pixel(14f);

    private static Font loadPixelFont() {
        try {
            return Font.createFont(Font.TRUETYPE_FONT, new File("src/fonts/PressStart2P-Regular.ttf"));
        } catch (Exception e) {
            // missing/corrupt font file: fall back to a system font so the
            // game still runs, just without the pixel look
            return new Font("Monospaced", Font.BOLD, 16);
        }
    }

    public static Font pixel(float size) {
        return PIXEL_BASE.deriveFont(Font.PLAIN, size);
    }

    /** Modern glass panel: soft drop shadow, dark translucent gradient fill
     *  with a faint top sheen, and a gold hairline border. */
    public static void drawPanel(Graphics2D g, int x, int y, int w, int h) {
        Object aaOld = g.getRenderingHint(RenderingHints.KEY_ANTIALIASING);
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
        Stroke strokeOld = g.getStroke();
        int r = 22;

        g.setColor(new Color(0, 0, 0, 90));
        g.fillRoundRect(x + 4, y + 7, w, h, r, r);

        g.setPaint(new GradientPaint(0, y, withAlpha(FILL_TOP, 234), 0, y + h, withAlpha(FILL_BOTTOM, 246)));
        g.fillRoundRect(x, y, w, h, r, r);

        g.setPaint(new GradientPaint(0, y, new Color(255, 255, 255, 26), 0, y + h / 3f, new Color(255, 255, 255, 0)));
        g.fillRoundRect(x + 2, y + 2, w - 4, h / 3, r, r);

        g.setStroke(new BasicStroke(3f));
        g.setColor(new Color(0, 0, 0, 150));
        g.drawRoundRect(x, y, w, h, r, r);
        g.setStroke(new BasicStroke(1.6f));
        g.setColor(withAlpha(BORDER_GOLD, 205));
        g.drawRoundRect(x + 2, y + 2, w - 4, h - 4, r - 4, r - 4);

        g.setStroke(strokeOld);
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, aaOld);
    }

    /** Small translucent chip - the HUD/hint variant of drawPanel: same glass
     *  look, but slimmer border and no drop shadow so it sits quietly on top
     *  of gameplay. */
    public static void drawChip(Graphics2D g, int x, int y, int w, int h) {
        Object aaOld = g.getRenderingHint(RenderingHints.KEY_ANTIALIASING);
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
        Stroke strokeOld = g.getStroke();
        int r = h; // fully pilled ends

        g.setColor(new Color(7, 8, 18, 185));
        g.fillRoundRect(x, y, w, h, r, r);
        g.setStroke(new BasicStroke(1.4f));
        g.setColor(withAlpha(BORDER_GOLD, 120));
        g.drawRoundRect(x, y, w, h, r, r);

        g.setStroke(strokeOld);
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, aaOld);
    }

    /** Gold selection pill behind the active menu row, with a solid accent
     *  bar on its left edge. */
    public static void drawSelectionPill(Graphics2D g, int x, int y, int w, int h) {
        Object aaOld = g.getRenderingHint(RenderingHints.KEY_ANTIALIASING);
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
        Stroke strokeOld = g.getStroke();
        int r = h;

        g.setPaint(new GradientPaint(x, y, new Color(255, 214, 82, 52), x + w, y, new Color(255, 214, 82, 20)));
        g.fillRoundRect(x, y, w, h, r, r);
        g.setStroke(new BasicStroke(1.3f));
        g.setColor(withAlpha(ACCENT, 140));
        g.drawRoundRect(x, y, w, h, r, r);
        g.setColor(ACCENT);
        g.fillRoundRect(x + 6, y + 6, 5, h - 12, 5, 5);

        g.setStroke(strokeOld);
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, aaOld);
    }

    /** Auto-sized bottom hint chip, centered on centerX with its text
     *  baseline placed so the chip is vertically centered on chipCenterY. */
    public static void drawHintBar(Graphics2D g, int centerX, int chipCenterY, String text) {
        g.setFont(FONT_SMALL);
        FontMetrics fm = g.getFontMetrics();
        int tw = fm.stringWidth(text);
        int padX = 27, h = 42;
        int x = centerX - tw / 2 - padX, y = chipCenterY - h / 2;
        drawChip(g, x, y, tw + padX * 2, h);
        g.setColor(TEXT_DIM);
        g.drawString(text, centerX - tw / 2, chipCenterY + fm.getAscent() / 2 - 2);
    }

    private static Color withAlpha(Color c, int alpha) {
        return new Color(c.getRed(), c.getGreen(), c.getBlue(), alpha);
    }

    /** Small gold triangle cursor pointing at a menu row, centered vertically on (x, y). */
    public static void drawCursor(Graphics2D g, int x, int y) {
        Polygon tri = new Polygon();
        tri.addPoint(x, y - 10);
        tri.addPoint(x, y + 10);
        tri.addPoint(x + 16, y);
        g.setColor(BORDER_OUTER);
        g.fillPolygon(tri);
        Polygon inner = new Polygon();
        inner.addPoint(x + 2, y - 7);
        inner.addPoint(x + 2, y + 7);
        inner.addPoint(x + 13, y);
        g.setColor(TEXT_SELECTED);
        g.fillPolygon(inner);
    }

    /** The three-triangle Triforce emblem, centered on cx, top edge at topY. */
    public static void drawTriforce(Graphics2D g, int cx, int topY, int size) {
        int half = size / 2;
        drawTriangle(g, cx, topY, size);
        drawTriangle(g, cx - half, topY + half, size);
        drawTriangle(g, cx + half, topY + half, size);
    }

    private static void drawTriangle(Graphics2D g, int cx, int topY, int size) {
        int half = size / 2;
        Polygon tri = new Polygon();
        tri.addPoint(cx, topY);
        tri.addPoint(cx - half, topY + size);
        tri.addPoint(cx + half, topY + size);
        g.setPaint(new GradientPaint(cx, topY, new Color(255, 226, 120), cx, topY + size, new Color(184, 132, 30)));
        g.fillPolygon(tri);
        g.setColor(BORDER_OUTER);
        g.drawPolygon(tri);
    }

    public static void drawShadowedText(Graphics2D g, String text, int x, int y, Color color) {
        g.setColor(Color.BLACK);
        g.drawString(text, x + 3, y + 3);
        g.setColor(color);
        g.drawString(text, x, y);
    }
}
