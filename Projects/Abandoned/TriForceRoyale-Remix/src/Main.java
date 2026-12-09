import game.GamePanel;
import net.NetworkSettings;
import net.RelayServer;

import javax.swing.JFrame;
import java.awt.Dimension;
import java.awt.Toolkit;

public class Main {
    public static void main(String[] args) throws Exception {
        for (String arg : args) {
            if (arg.equals("-host") || arg.equals("--host")) {
                runAsRelayServer();
                return;
            }
        }
        runGame();
    }

    /** "java -jar TriforceRoyale.jar -host" runs just the multiplayer relay
     *  server (no game window) on the port from config.conf, so one player
     *  (or a dedicated machine) can host the session everyone else's game
     *  client connects to. */
    private static void runAsRelayServer() throws Exception {
        NetworkSettings settings = NetworkSettings.load();
        System.out.println("Triforce Royale - hosting mode");
        RelayServer.start(settings.port);
    }

    private static void runGame() {
        JFrame window = new JFrame("Triforce Royale");
        window.setDefaultCloseOperation(JFrame.EXIT_ON_CLOSE);
        window.setResizable(true);
        window.setIgnoreRepaint(true);

        GamePanel gamePanel = new GamePanel();
        gamePanel.setIgnoreRepaint(true);
        gamePanel.setOwnerFrame(window);

        Dimension screen = Toolkit.getDefaultToolkit().getScreenSize();
        int initialW = Math.min(1920, (int) (screen.width * 0.95));
        int initialH = Math.min(1080, (int) (screen.height * 0.9));
        gamePanel.setPreferredSize(new Dimension(initialW, initialH));

        window.add(gamePanel);
        window.pack();
        window.setMinimumSize(new Dimension(480, 460));
        window.setLocationRelativeTo(null);
        window.setVisible(true);

        gamePanel.requestFocusInWindow();
        gamePanel.startGameThread();
    }
}
