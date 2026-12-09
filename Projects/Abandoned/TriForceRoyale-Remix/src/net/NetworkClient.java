package net;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.OutputStreamWriter;
import java.io.PrintWriter;
import java.net.Socket;
import java.util.concurrent.ConcurrentLinkedQueue;

/** Game-side connection to a RelayServer: hosting gets you a short code to
 *  share, joining consumes one. Once paired, send()/poll() exchange the
 *  game's own line-based protocol (see GamePanel's multiplayer sync code)
 *  with whoever you're paired with - the relay server itself doesn't
 *  interpret any of it. All connect calls run on a background thread so the
 *  game loop never blocks on network I/O. */
public class NetworkClient {
    public enum Status { IDLE, CONNECTING, WAITING_FOR_PEER, PAIRED, DISCONNECTED, ERROR }

    private volatile Status status = Status.IDLE;
    private volatile String roomCode;
    private volatile String lastError;

    private Socket socket;
    private BufferedReader in;
    private PrintWriter out;
    private final ConcurrentLinkedQueue<String> incoming = new ConcurrentLinkedQueue<>();

    public Status getStatus() { return status; }
    public String getRoomCode() { return roomCode; }
    public String getLastError() { return lastError; }

    public void hostGame(String serverAddress) {
        status = Status.CONNECTING;
        Thread t = new Thread(() -> {
            try {
                connect(serverAddress);
                out.println("HOST");
                String resp = in.readLine();
                if (resp == null || !resp.startsWith("CODE ")) {
                    fail("Relay server did not return a room code");
                    return;
                }
                roomCode = resp.substring(5).trim();
                status = Status.WAITING_FOR_PEER;

                String paired = in.readLine();
                if (!"PAIRED".equals(paired)) {
                    fail("Connection closed before a friend joined");
                    return;
                }
                status = Status.PAIRED;
                startReaderLoop();
            } catch (IOException e) {
                fail("Could not reach relay server: " + e.getMessage());
            }
        });
        t.setDaemon(true);
        t.start();
    }

    public void joinGame(String serverAddress, String code) {
        status = Status.CONNECTING;
        Thread t = new Thread(() -> {
            try {
                connect(serverAddress);
                out.println("JOIN " + code.trim().toUpperCase());
                String resp = in.readLine();
                if ("PAIRED".equals(resp)) {
                    roomCode = code.trim().toUpperCase();
                    status = Status.PAIRED;
                    startReaderLoop();
                } else if (resp != null && resp.startsWith("ERROR")) {
                    fail(resp.substring(5).trim());
                } else {
                    fail("Unexpected response from relay server");
                }
            } catch (IOException e) {
                fail("Could not reach relay server: " + e.getMessage());
            }
        });
        t.setDaemon(true);
        t.start();
    }

    private void connect(String serverAddress) throws IOException {
        String[] parts = serverAddress.split(":");
        String host = parts[0];
        int port = parts.length > 1 ? Integer.parseInt(parts[1].trim()) : 5050;
        socket = new Socket(host, port);
        socket.setTcpNoDelay(true);
        in = new BufferedReader(new InputStreamReader(socket.getInputStream()));
        out = new PrintWriter(new OutputStreamWriter(socket.getOutputStream()), true);
    }

    private void startReaderLoop() {
        Thread reader = new Thread(() -> {
            try {
                String line;
                while ((line = in.readLine()) != null) {
                    incoming.add(line);
                }
            } catch (IOException ignored) {
            }
            if (status == Status.PAIRED) status = Status.DISCONNECTED;
        });
        reader.setDaemon(true);
        reader.start();
    }

    private void fail(String message) {
        lastError = message;
        status = Status.ERROR;
    }

    public void send(String line) {
        if (out != null && status == Status.PAIRED) {
            out.println(line);
        }
    }

    /** Non-blocking; returns null if nothing new has arrived. */
    public String poll() {
        return incoming.poll();
    }

    public void disconnect() {
        status = Status.IDLE;
        roomCode = null;
        incoming.clear();
        if (socket != null) {
            try { socket.close(); } catch (IOException ignored) { }
        }
    }
}
