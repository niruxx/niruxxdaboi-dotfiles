package game;

import java.awt.event.KeyEvent;
import java.awt.event.KeyListener;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/** Tracks held keys (movement), single-fire "just pressed" edges (menu
 *  navigation, attack, item use), and raw typed characters (for text-entry
 *  fields like the multiplayer join code / relay address). Controls match
 *  src/images/help-menu.png: WASD move, J attack, K bomb, L arrow, I grab,
 *  P pause, Enter confirm, Esc quit. */
public class KeyHandler implements KeyListener {
    private final Set<Integer> held = new HashSet<>();
    private final Set<Integer> justPressed = new HashSet<>();
    private final List<Character> typedChars = new ArrayList<>();
    private int lastKeyCode = -1;

    // Rebindable action keys (defaults match src/images/help-menu.png).
    private int attackKey = KeyEvent.VK_J;
    private int bombKey = KeyEvent.VK_K;
    private int arrowKey = KeyEvent.VK_L;
    private int grabKey = KeyEvent.VK_I;
    private int pauseKey = KeyEvent.VK_P;

    public void setAttackKey(int code) { attackKey = code; }
    public void setBombKey(int code) { bombKey = code; }
    public void setArrowKey(int code) { arrowKey = code; }
    public void setGrabKey(int code) { grabKey = code; }
    public void setPauseKey(int code) { pauseKey = code; }
    public int getAttackKey() { return attackKey; }
    public int getBombKey() { return bombKey; }
    public int getArrowKey() { return arrowKey; }
    public int getGrabKey() { return grabKey; }
    public int getPauseKey() { return pauseKey; }

    @Override
    public void keyPressed(KeyEvent e) {
        int code = e.getKeyCode();
        if (held.add(code)) {
            justPressed.add(code);
            lastKeyCode = code;
        }
    }

    /** For control-remapping UI: returns the most recent fresh key press (not
     *  an OS auto-repeat) since the last call, or -1 if none. */
    public int consumeLastKeyCode() {
        int c = lastKeyCode;
        lastKeyCode = -1;
        return c;
    }

    @Override
    public void keyReleased(KeyEvent e) {
        held.remove(e.getKeyCode());
    }

    @Override
    public void keyTyped(KeyEvent e) {
        char c = e.getKeyChar();
        if (!Character.isISOControl(c)) {
            typedChars.add(c);
        }
    }

    /** Drains and returns any characters typed since the last call, for
     *  text-entry UI (join code, relay server address). */
    public List<Character> consumeTyped() {
        List<Character> copy = new ArrayList<>(typedChars);
        typedChars.clear();
        return copy;
    }

    public boolean backspacePressed() { return consumePressed(KeyEvent.VK_BACK_SPACE); }

    public boolean isHeld(int code) {
        return held.contains(code);
    }

    /** Returns true once per physical key press, then clears until released+pressed again. */
    public boolean consumePressed(int code) {
        return justPressed.remove(code);
    }

    public boolean up() { return isHeld(KeyEvent.VK_W) || isHeld(KeyEvent.VK_UP); }
    public boolean down() { return isHeld(KeyEvent.VK_S) || isHeld(KeyEvent.VK_DOWN); }
    public boolean left() { return isHeld(KeyEvent.VK_A) || isHeld(KeyEvent.VK_LEFT); }
    public boolean right() { return isHeld(KeyEvent.VK_D) || isHeld(KeyEvent.VK_RIGHT); }

    public boolean attackPressed() { return consumePressed(attackKey); }
    public boolean bombPressed() { return consumePressed(bombKey); }
    public boolean arrowPressed() { return consumePressed(arrowKey); }
    public boolean grabPressed() { return consumePressed(grabKey); }
    public boolean sprintHeld() { return isHeld(KeyEvent.VK_SHIFT); }
    public boolean inventoryPressed() { return consumePressed(KeyEvent.VK_TAB); }
    public boolean pausePressed() { return consumePressed(pauseKey); }
    public boolean enterPressed() { return consumePressed(KeyEvent.VK_ENTER); }
    public boolean escPressed() { return consumePressed(KeyEvent.VK_ESCAPE); }
    public boolean menuUpPressed() { return consumePressed(KeyEvent.VK_W) || consumePressed(KeyEvent.VK_UP); }
    public boolean menuDownPressed() { return consumePressed(KeyEvent.VK_S) || consumePressed(KeyEvent.VK_DOWN); }
    public boolean menuLeftPressed() { return consumePressed(KeyEvent.VK_A) || consumePressed(KeyEvent.VK_LEFT); }
    public boolean menuRightPressed() { return consumePressed(KeyEvent.VK_D) || consumePressed(KeyEvent.VK_RIGHT); }
}
