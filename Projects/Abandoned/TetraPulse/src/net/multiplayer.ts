import Peer, { type DataConnection } from "peerjs";
import type { MpMessage } from "../engine/types";

const MP_PEER_PREFIX = "tetrapulse-";
const CODE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

export type MpRole = "host" | "guest" | null;

export interface MultiplayerCallbacks {
  onHostWaiting?: () => void;
  onHostError?: (msg: string) => void;
  onOpponentConnected?: () => void;
  onOpponentDisconnected?: () => void;
  onJoinConnected?: () => void;
  onJoinStatus?: (msg: string) => void;
  onJoinError?: (msg: string) => void;
  onData?: (data: MpMessage) => void;
  onStartReceived?: () => void;
}

export class MultiplayerSession {
  private peer: Peer | null = null;
  private conn: DataConnection | null = null;
  role: MpRole = null;

  constructor(private callbacks: MultiplayerCallbacks) {}

  setCallbacks(callbacks: MultiplayerCallbacks) {
    this.callbacks = callbacks;
  }

  static generateCode(): string {
    let code = "";
    for (let i = 0; i < 6; i++) code += CODE_CHARS[(Math.random() * CODE_CHARS.length) | 0];
    return code;
  }

  host(code: string) {
    this.role = "host";
    try {
      this.peer = new Peer(MP_PEER_PREFIX + code);
      this.peer.on("open", () => this.callbacks.onHostWaiting?.());
      this.peer.on("connection", (conn) => {
        this.conn = conn;
        conn.on("open", () => this.callbacks.onOpponentConnected?.());
        conn.on("data", (data) => this.callbacks.onData?.(data as MpMessage));
        conn.on("close", () => this.callbacks.onOpponentDisconnected?.());
        conn.on("error", () => this.callbacks.onHostError?.("Connection error."));
      });
      this.peer.on("error", (e) => this.callbacks.onHostError?.("Server error: " + e.type));
    } catch {
      this.callbacks.onHostError?.("PeerJS unavailable. Check connection.");
    }
  }

  join(code: string) {
    this.role = "guest";
    try {
      this.peer = new Peer();
      this.peer.on("open", () => {
        this.conn = this.peer!.connect(MP_PEER_PREFIX + code, { reliable: true });
        this.conn.on("open", () => this.callbacks.onJoinConnected?.());
        this.conn.on("data", (data) => {
          const msg = data as MpMessage;
          if (msg.type === "start") this.callbacks.onStartReceived?.();
          else this.callbacks.onData?.(msg);
        });
        this.conn.on("close", () => this.callbacks.onJoinError?.("Disconnected."));
        this.conn.on("error", () => this.callbacks.onJoinError?.("Connection failed."));
      });
      this.peer.on("error", (e) => this.callbacks.onJoinError?.("Error: " + e.type));
    } catch {
      this.callbacks.onJoinError?.("PeerJS unavailable.");
    }
  }

  send(data: MpMessage) {
    if (this.conn?.open) {
      try {
        this.conn.send(data);
      } catch {
        /* best effort */
      }
    }
  }

  sendStart() {
    this.send({ type: "start" });
  }

  get connected(): boolean {
    return !!this.conn?.open;
  }

  cleanup() {
    try {
      this.conn?.close();
    } catch {
      /* ignore */
    }
    try {
      this.peer?.destroy();
    } catch {
      /* ignore */
    }
    this.conn = null;
    this.peer = null;
    this.role = null;
  }
}
