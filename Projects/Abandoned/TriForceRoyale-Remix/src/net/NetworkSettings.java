package net;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileWriter;
import java.io.IOException;
import java.io.PrintWriter;
import java.util.Properties;

/** Reads the central multiplayer relay server's address out of config.conf
 *  (same directory as the game). Whoever runs the game with -host hosts
 *  that server; every other player's client just connects to it here - the
 *  address isn't something players configure in-game. */
public class NetworkSettings {
    private static final File FILE = new File("config.conf");

    public String host = "localhost";
    public int port = 5050;

    public static NetworkSettings load() {
        NetworkSettings s = new NetworkSettings();
        if (!FILE.exists()) {
            s.writeDefaultTemplate();
            return s;
        }
        Properties p = new Properties();
        try (FileInputStream in = new FileInputStream(FILE)) {
            p.load(in);
            s.host = p.getProperty("host", s.host).trim();
            s.port = Integer.parseInt(p.getProperty("port", String.valueOf(s.port)).trim());
        } catch (IOException | NumberFormatException ignored) {
        }
        return s;
    }

    public String address() {
        return host + ":" + port;
    }

    private void writeDefaultTemplate() {
        try (PrintWriter out = new PrintWriter(new FileWriter(FILE))) {
            out.println("# Triforce Royale multiplayer relay server.");
            out.println("# Run \"java -jar TriforceRoyale.jar -host\" (or the RelayServer launch");
            out.println("# config in VS Code) on whichever machine should host this server, then");
            out.println("# point every player's game at it below.");
            out.println("host=localhost");
            out.println("port=5050");
        } catch (IOException ignored) {
        }
    }
}
