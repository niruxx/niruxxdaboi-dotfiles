package net;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.OutputStreamWriter;
import java.io.PrintWriter;
import java.net.ServerSocket;
import java.net.Socket;
import java.security.SecureRandom;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.TimeUnit;

/**
 * Standalone relay server for Triforce Royale's multiplayer. It knows
 * nothing about the game itself - it just pairs two sockets by a short code
 * and then blindly pipes text lines between them.
 *
 * One player's client sends "HOST" and gets back a code; the other's sends
 * "JOIN <code>" on the same server to be paired with them. Whoever wants
 * friends to connect over the internet needs one machine reachable by both
 * players running this - either "java -jar TriforceRoyale.jar -host" (reads
 * the port from config.conf) or "java -cp bin net.RelayServer [port]"
 * directly. Every player's own game client then points at that address via
 * config.conf.
 */
public class RelayServer {
    private static final String CODE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"; // no 0/O/1/I
    private static final SecureRandom RNG = new SecureRandom();
    private static final ConcurrentHashMap<String, PendingHost> pending = new ConcurrentHashMap<>();

    public static void main(String[] args) throws IOException {
        int port = args.length > 0 ? Integer.parseInt(args[0]) : 5050;
        start(port);
    }

    public static void start(int port) throws IOException {
        try (ServerSocket server = new ServerSocket(port)) {
            System.out.println("Triforce Royale relay server listening on port " + port);
            while (true) {
                Socket client = server.accept();
                new Thread(() -> handleClient(client)).start();
            }
        }
    }

    private static void handleClient(Socket client) {
        try {
            client.setTcpNoDelay(true);
            BufferedReader in = new BufferedReader(new InputStreamReader(client.getInputStream()));
            PrintWriter out = new PrintWriter(new OutputStreamWriter(client.getOutputStream()), true);

            String first = in.readLine();
            if (first == null) { closeQuietly(client); return; }

            if (first.equals("HOST")) {
                handleHost(client, in, out);
            } else if (first.startsWith("JOIN ")) {
                handleJoin(client, in, out, first.substring(5).trim());
            } else {
                out.println("ERROR unknown command");
                closeQuietly(client);
            }
        } catch (IOException e) {
            closeQuietly(client);
        }
    }

    private static void handleHost(Socket client, BufferedReader in, PrintWriter out) {
        String code = uniqueCode();
        PendingHost ph = new PendingHost(client, out);
        pending.put(code, ph);
        out.println("CODE " + code);
        System.out.println("Room " + code + " opened, waiting for a joiner...");

        Socket peer;
        try {
            peer = ph.peerReady.get(10, TimeUnit.MINUTES);
        } catch (Exception e) {
            pending.remove(code);
            closeQuietly(client);
            return;
        }
        pump(in, ph.peerOut, client, peer);
    }

    private static void handleJoin(Socket client, BufferedReader in, PrintWriter out, String code) {
        PendingHost ph = pending.remove(code);
        if (ph == null) {
            out.println("ERROR no such code");
            closeQuietly(client);
            return;
        }
        try {
            ph.peerOut = new PrintWriter(new OutputStreamWriter(client.getOutputStream()), true);
        } catch (IOException e) {
            closeQuietly(client);
            return;
        }
        out.println("PAIRED");
        ph.out.println("PAIRED");
        System.out.println("Room " + code + " paired.");
        ph.peerReady.complete(client);
        pump(in, ph.out, client, ph.socket);
    }

    /** Blocking read-loop that forwards every line from src to dst until
     *  either side disconnects, then closes both sockets. */
    private static void pump(BufferedReader src, PrintWriter dst, Socket a, Socket b) {
        try {
            String line;
            while ((line = src.readLine()) != null) {
                dst.println(line);
            }
        } catch (IOException ignored) {
        } finally {
            closeQuietly(a);
            closeQuietly(b);
        }
    }

    private static String uniqueCode() {
        String code;
        do {
            StringBuilder sb = new StringBuilder(5);
            for (int i = 0; i < 5; i++) sb.append(CODE_CHARS.charAt(RNG.nextInt(CODE_CHARS.length())));
            code = sb.toString();
        } while (pending.containsKey(code));
        return code;
    }

    private static void closeQuietly(Socket s) {
        try { s.close(); } catch (IOException ignored) { }
    }

    private static class PendingHost {
        final Socket socket;
        final PrintWriter out;
        volatile PrintWriter peerOut;
        final CompletableFuture<Socket> peerReady = new CompletableFuture<>();

        PendingHost(Socket socket, PrintWriter out) {
            this.socket = socket;
            this.out = out;
        }
    }
}
