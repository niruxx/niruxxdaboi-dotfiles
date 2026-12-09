import Peer, { type DataConnection } from "peerjs";
import type { ChatWireMessage } from "../engine/types";

const CHAT_HUB_ID = "tetrapulse-global-chat-hub-v1";

export type ChatStatus = "connecting" | "connected" | "disconnected";

export interface ChatCallbacks {
  onStatusChange: (status: ChatStatus) => void;
  onMessage: (name: string | null, text: string, isSelf: boolean, isSystem: boolean) => void;
}

export class GlobalChat {
  private peer: Peer | null = null;
  private isHub = false;
  private conn: DataConnection | null = null;
  private conns = new Map<string, DataConnection>();
  private names = new Map<string, string>();
  private reconnectTimer: ReturnType<typeof setTimeout> | null = null;
  private username: string;

  constructor(
    private callbacks: ChatCallbacks,
    username: string,
  ) {
    this.username = username;
  }

  start() {
    this.initNetwork();
  }

  setUsername(name: string) {
    this.username = name;
    if (!this.isHub && this.conn?.open) {
      try {
        this.conn.send({ type: "hello", name } satisfies ChatWireMessage);
      } catch {
        /* ignore */
      }
    }
  }

  send(text: string) {
    const trimmed = text.trim().slice(0, 180);
    if (!trimmed) return;
    this.callbacks.onMessage(this.username, trimmed, true, false);
    const payload: ChatWireMessage = { type: "chat", name: this.username, text: trimmed };
    if (this.isHub) this.broadcast(payload, null);
    else if (this.conn?.open) {
      try {
        this.conn.send(payload);
      } catch {
        /* ignore */
      }
    }
  }

  destroy() {
    if (this.reconnectTimer) clearTimeout(this.reconnectTimer);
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
    this.conns.clear();
    this.names.clear();
  }

  private broadcast(payload: ChatWireMessage, exceptPeerId: string | null) {
    for (const [pid, conn] of this.conns) {
      if (pid === exceptPeerId || !conn.open) continue;
      try {
        conn.send(payload);
      } catch {
        /* ignore */
      }
    }
  }

  private scheduleReconnect() {
    this.isHub = false;
    this.conn = null;
    this.callbacks.onStatusChange("disconnected");
    if (this.reconnectTimer) clearTimeout(this.reconnectTimer);
    this.reconnectTimer = setTimeout(() => this.initNetwork(), 1200 + Math.random() * 1800);
  }

  private joinAsClient() {
    try {
      this.peer?.destroy();
    } catch {
      /* ignore */
    }
    this.peer = new Peer();
    this.peer.on("open", () => {
      this.conn = this.peer!.connect(CHAT_HUB_ID, { reliable: true });
      this.conn.on("open", () => {
        this.callbacks.onStatusChange("connected");
        try {
          this.conn!.send({ type: "hello", name: this.username } satisfies ChatWireMessage);
        } catch {
          /* ignore */
        }
      });
      this.conn.on("data", (data) => this.handleClientData(data as ChatWireMessage));
      this.conn.on("close", () => this.scheduleReconnect());
      this.conn.on("error", () => this.scheduleReconnect());
    });
    this.peer.on("error", () => this.scheduleReconnect());
    this.peer.on("disconnected", () => this.scheduleReconnect());
  }

  private initNetwork() {
    if (this.reconnectTimer) clearTimeout(this.reconnectTimer);
    this.callbacks.onStatusChange("connecting");
    try {
      this.peer = new Peer(CHAT_HUB_ID);
    } catch {
      this.scheduleReconnect();
      return;
    }
    this.peer.on("open", () => {
      this.isHub = true;
      this.callbacks.onStatusChange("connected");
    });
    this.peer.on("connection", (conn) => {
      this.conns.set(conn.peer, conn);
      conn.on("data", (data) => this.handleHubData(conn, data as ChatWireMessage));
      conn.on("close", () => {
        const nm = this.names.get(conn.peer);
        this.names.delete(conn.peer);
        this.conns.delete(conn.peer);
        if (nm) {
          this.callbacks.onMessage(null, `${nm} left the chat`, false, true);
          this.broadcast({ type: "sys", text: `${nm} left the chat` }, null);
        }
      });
    });
    this.peer.on("error", () => {
      if (this.isHub) {
        this.scheduleReconnect();
        return;
      }
      this.joinAsClient();
    });
  }

  private handleHubData(conn: DataConnection, data: ChatWireMessage) {
    if (!data?.type) return;
    if (data.type === "hello") {
      const nm = String(data.name || "Player").trim().slice(0, 16) || "Player";
      const isNew = !this.names.has(conn.peer);
      this.names.set(conn.peer, nm);
      if (isNew) {
        this.callbacks.onMessage(null, `${nm} joined the chat`, false, true);
        this.broadcast({ type: "sys", text: `${nm} joined the chat` }, conn.peer);
      }
    } else if (data.type === "chat") {
      this.callbacks.onMessage(data.name, String(data.text || "").slice(0, 180), false, false);
      this.broadcast(data, conn.peer);
    }
  }

  private handleClientData(data: ChatWireMessage) {
    if (!data?.type) return;
    if (data.type === "chat") this.callbacks.onMessage(data.name, String(data.text || "").slice(0, 180), false, false);
    else if (data.type === "sys") this.callbacks.onMessage(null, String(data.text || ""), false, true);
  }
}
