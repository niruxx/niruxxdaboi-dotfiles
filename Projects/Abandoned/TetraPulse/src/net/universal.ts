import Peer, { type DataConnection } from "peerjs";
import type { Board, UniversalPlayer, UniversalWireMessage, WireCurPiece } from "../engine/types";

const UNIVERSAL_HUB_ID = "tetrapulse-universal-lobby-hub-v1";
export const UNIVERSAL_MAX_PLAYERS = 8;
const READY_COUNTDOWN_MS = 3000;

export type UniversalStatus = "connecting" | "connected" | "disconnected";

export interface UniversalCallbacks {
  onStatusChange: (status: UniversalStatus) => void;
  onRoster: (players: UniversalPlayer[], selfId: string | null) => void;
  onMatchStart: () => void;
  onOpponentState: (peerId: string, board: Board, cur: WireCurPiece | null, score: number, lines: number) => void;
  onOpponentEliminated: (peerId: string) => void;
  onGarbageReceived: (count: number, holeCol: number) => void;
  onMatchEnd: (winnerPeerId: string | null, winnerName: string | null) => void;
}

/**
 * Global "Universal" battle-royale room. Backend-less like the rest of the app: one
 * client claims the well-known peer ID and becomes the relay hub (and also keeps the
 * authoritative roster/round state); everyone else connects to it as a spoke. Mirrors
 * GlobalChat's hub-election/reconnect skeleton, with room-state authority layered on top.
 */
export class UniversalSession {
  private peer: Peer | null = null;
  private isHub = false;
  private selfId: string | null = null;

  // Spoke-side
  private conn: DataConnection | null = null;

  // Hub-side authority
  private conns = new Map<string, DataConnection>();
  private players = new Map<string, UniversalPlayer>();
  private matchActive = false;
  private roundParticipants = new Set<string>();
  private countdownTimer: ReturnType<typeof setTimeout> | null = null;

  private reconnectTimer: ReturnType<typeof setTimeout> | null = null;
  private username: string;
  private started = false;

  constructor(
    private callbacks: UniversalCallbacks,
    username: string,
  ) {
    this.username = username;
  }

  get id(): string | null {
    return this.selfId;
  }

  /** Idempotent — safe to call on every UniversalLobby mount. Only actually connects once,
   *  and only after callbacks have been bound, so the initial roster is never lost to a race. */
  start() {
    if (this.started) return;
    this.started = true;
    this.initNetwork();
  }

  setCallbacks(callbacks: UniversalCallbacks) {
    this.callbacks = callbacks;
  }

  setUsername(name: string) {
    this.username = name;
    if (this.isHub && this.selfId) {
      this.registerPlayer(this.selfId, name);
    } else if (this.conn?.open) {
      try {
        this.conn.send({ type: "u-hello", name } satisfies UniversalWireMessage);
      } catch {
        /* ignore */
      }
    }
  }

  setReady(ready: boolean) {
    this.send({ type: "u-ready", ready });
  }

  sendState(board: Board, cur: WireCurPiece | null, score: number, lines: number) {
    this.send({ type: "u-state", from: this.selfId ?? "", board, cur, score, lines });
  }

  sendGarbage(targetPeerId: string, count: number, holeCol: number) {
    this.send({ type: "u-garbage", from: this.selfId ?? "", targetPeerId, count, holeCol });
  }

  sendEliminated() {
    this.send({ type: "u-eliminated", from: this.selfId ?? "" });
  }

  destroy() {
    if (this.reconnectTimer) clearTimeout(this.reconnectTimer);
    if (this.countdownTimer) clearTimeout(this.countdownTimer);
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
    this.players.clear();
  }

  // ── Outbound dispatch: hub applies locally, spokes forward through the hub connection ──
  private send(msg: UniversalWireMessage) {
    if (this.isHub) {
      this.applyLocalHubAction(msg);
    } else if (this.conn?.open) {
      try {
        this.conn.send(msg);
      } catch {
        /* ignore */
      }
    }
  }

  private applyLocalHubAction(msg: UniversalWireMessage) {
    if (!this.selfId) return;
    switch (msg.type) {
      case "u-ready":
        this.applyReady(this.selfId, msg.ready);
        break;
      case "u-state":
        this.applyState(this.selfId, msg.board, msg.cur, msg.score, msg.lines);
        break;
      case "u-garbage":
        this.routeGarbage(this.selfId, msg.targetPeerId, msg.count, msg.holeCol);
        break;
      case "u-eliminated":
        this.applyEliminated(this.selfId);
        break;
      default:
        break;
    }
  }

  // ── Hub-side: authoritative state + relay, called for both local and remote actions ──
  private registerPlayer(peerId: string, name: string) {
    if (!this.players.has(peerId) && this.players.size >= UNIVERSAL_MAX_PLAYERS) return;
    const existing = this.players.get(peerId);
    this.players.set(peerId, {
      peerId,
      name,
      ready: existing?.ready ?? false,
      alive: existing?.alive ?? false,
      score: existing?.score ?? 0,
      lines: existing?.lines ?? 0,
    });
    this.broadcastRoster();
  }

  private applyReady(peerId: string, ready: boolean) {
    const p = this.players.get(peerId);
    if (!p) return;
    p.ready = ready;
    this.broadcastRoster();
    this.maybeStartMatch();
  }

  private applyState(peerId: string, board: Board, cur: WireCurPiece | null, score: number, lines: number) {
    const p = this.players.get(peerId);
    if (p) {
      p.score = score;
      p.lines = lines;
    }
    const msg: UniversalWireMessage = { type: "u-state", from: peerId, board, cur, score, lines };
    for (const [pid, conn] of this.conns) {
      if (pid === peerId || !conn.open) continue;
      try {
        conn.send(msg);
      } catch {
        /* ignore */
      }
    }
  }

  private routeGarbage(fromPeerId: string, targetPeerId: string, count: number, holeCol: number) {
    if (targetPeerId === this.selfId) {
      this.callbacks.onGarbageReceived(count, holeCol);
      return;
    }
    const conn = this.conns.get(targetPeerId);
    if (conn?.open) {
      try {
        conn.send({ type: "u-garbage", from: fromPeerId, targetPeerId, count, holeCol } satisfies UniversalWireMessage);
      } catch {
        /* ignore */
      }
    }
  }

  private applyEliminated(peerId: string) {
    const p = this.players.get(peerId);
    if (p) p.alive = false;
    const msg: UniversalWireMessage = { type: "u-eliminated", from: peerId };
    for (const [pid, conn] of this.conns) {
      if (pid === peerId || !conn.open) continue;
      try {
        conn.send(msg);
      } catch {
        /* ignore */
      }
    }
    this.checkForWinner();
  }

  private maybeStartMatch() {
    if (this.matchActive) return;
    const readyCount = Array.from(this.players.values()).filter((p) => p.ready).length;
    if (readyCount >= 2 && !this.countdownTimer) {
      this.countdownTimer = setTimeout(() => {
        this.countdownTimer = null;
        const readyIds = new Set(
          Array.from(this.players.values())
            .filter((p) => p.ready)
            .map((p) => p.peerId),
        );
        if (readyIds.size < 2) return;
        this.matchActive = true;
        this.roundParticipants = readyIds;
        for (const p of this.players.values()) p.alive = readyIds.has(p.peerId);
        // Broadcast the roster (with this round's alive flags) before the start signal,
        // so spokes have accurate opponent state the instant they transition screens.
        this.broadcastRoster();
        const msg: UniversalWireMessage = { type: "u-start", countdownMs: 0 };
        for (const conn of this.conns.values()) {
          if (conn.open)
            try {
              conn.send(msg);
            } catch {
              /* ignore */
            }
        }
        this.callbacks.onMatchStart();
      }, READY_COUNTDOWN_MS);
    } else if (readyCount < 2 && this.countdownTimer) {
      clearTimeout(this.countdownTimer);
      this.countdownTimer = null;
    }
  }

  private checkForWinner() {
    if (!this.matchActive) return;
    const aliveInRound = Array.from(this.roundParticipants).filter((id) => this.players.get(id)?.alive);
    if (aliveInRound.length > 1) return;
    this.matchActive = false;
    const winnerId = aliveInRound[0] ?? null;
    const winner = winnerId ? (this.players.get(winnerId) ?? null) : null;
    const msg: UniversalWireMessage = { type: "u-winner", peerId: winnerId, name: winner?.name ?? null };
    for (const conn of this.conns.values()) {
      if (conn.open)
        try {
          conn.send(msg);
        } catch {
          /* ignore */
        }
    }
    for (const p of this.players.values()) {
      p.ready = false;
      p.alive = false;
    }
    this.roundParticipants = new Set();
    this.broadcastRoster();
    this.callbacks.onMatchEnd(winnerId, winner?.name ?? null);
  }

  private broadcastRoster() {
    const list = Array.from(this.players.values());
    const msg: UniversalWireMessage = { type: "u-roster", players: list };
    for (const conn of this.conns.values()) {
      if (conn.open)
        try {
          conn.send(msg);
        } catch {
          /* ignore */
        }
    }
    this.callbacks.onRoster(list, this.selfId);
  }

  private applyIncoming(fromPeerId: string, msg: UniversalWireMessage) {
    switch (msg.type) {
      case "u-hello":
        this.registerPlayer(fromPeerId, msg.name);
        break;
      case "u-ready":
        this.applyReady(fromPeerId, msg.ready);
        break;
      case "u-state":
        this.applyState(fromPeerId, msg.board, msg.cur, msg.score, msg.lines);
        this.callbacks.onOpponentState(fromPeerId, msg.board, msg.cur, msg.score, msg.lines);
        break;
      case "u-garbage":
        this.routeGarbage(fromPeerId, msg.targetPeerId, msg.count, msg.holeCol);
        break;
      case "u-eliminated":
        this.applyEliminated(fromPeerId);
        this.callbacks.onOpponentEliminated(fromPeerId);
        break;
      default:
        break;
    }
  }

  // ── Spoke-side: trust the hub's pre-filtered stream, map straight to callbacks ──
  private handleSpokeInbound(data: UniversalWireMessage) {
    switch (data.type) {
      case "u-roster":
        this.callbacks.onRoster(data.players, this.selfId);
        break;
      case "u-start":
        this.matchActive = true;
        this.callbacks.onMatchStart();
        break;
      case "u-state":
        this.callbacks.onOpponentState(data.from, data.board, data.cur, data.score, data.lines);
        break;
      case "u-garbage":
        this.callbacks.onGarbageReceived(data.count, data.holeCol);
        break;
      case "u-eliminated":
        this.callbacks.onOpponentEliminated(data.from);
        break;
      case "u-winner":
        this.matchActive = false;
        this.callbacks.onMatchEnd(data.peerId, data.name);
        break;
      default:
        break;
    }
  }

  // ── Connection lifecycle (mirrors GlobalChat's hub-election/reconnect pattern) ──
  private initNetwork() {
    if (this.reconnectTimer) clearTimeout(this.reconnectTimer);
    this.callbacks.onStatusChange("connecting");
    try {
      this.peer = new Peer(UNIVERSAL_HUB_ID);
    } catch {
      this.scheduleReconnect();
      return;
    }
    this.peer.on("open", (id) => {
      this.isHub = true;
      this.selfId = id;
      this.callbacks.onStatusChange("connected");
      this.registerPlayer(id, this.username);
    });
    this.peer.on("connection", (conn) => {
      if (this.players.size >= UNIVERSAL_MAX_PLAYERS && !this.players.has(conn.peer)) {
        try {
          conn.close();
        } catch {
          /* ignore */
        }
        return;
      }
      this.conns.set(conn.peer, conn);
      conn.on("data", (data) => this.applyIncoming(conn.peer, data as UniversalWireMessage));
      conn.on("close", () => {
        const wasAlive = this.players.get(conn.peer)?.alive;
        this.conns.delete(conn.peer);
        this.players.delete(conn.peer);
        if (this.matchActive && wasAlive) {
          this.roundParticipants.delete(conn.peer);
          this.checkForWinner();
        }
        this.broadcastRoster();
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

  private joinAsClient() {
    try {
      this.peer?.destroy();
    } catch {
      /* ignore */
    }
    this.peer = new Peer();
    this.peer.on("open", (id) => {
      this.selfId = id;
      this.conn = this.peer!.connect(UNIVERSAL_HUB_ID, { reliable: true });
      this.conn.on("open", () => {
        this.callbacks.onStatusChange("connected");
        try {
          this.conn!.send({ type: "u-hello", name: this.username } satisfies UniversalWireMessage);
        } catch {
          /* ignore */
        }
      });
      this.conn.on("data", (data) => this.handleSpokeInbound(data as UniversalWireMessage));
      this.conn.on("close", () => this.scheduleReconnect());
      this.conn.on("error", () => this.scheduleReconnect());
    });
    this.peer.on("error", () => this.scheduleReconnect());
    this.peer.on("disconnected", () => this.scheduleReconnect());
  }

  private scheduleReconnect() {
    this.isHub = false;
    this.conn = null;
    this.selfId = null;
    this.matchActive = false;
    this.callbacks.onStatusChange("disconnected");
    if (this.reconnectTimer) clearTimeout(this.reconnectTimer);
    this.reconnectTimer = setTimeout(() => this.initNetwork(), 1200 + Math.random() * 1800);
  }
}
