# 🟦 TetraPulse

**A polished desktop Tetris — Zen and Competitive modes, peer-to-peer multiplayer, and a global chat, with zero backend.**

Built with [Tauri 2](https://tauri.app/), React 19, TypeScript, and Tailwind CSS v4.

<p>
  <img src="https://img.shields.io/badge/desktop-Tauri%202-24c8db?style=flat-square" alt="tauri 2">
  <img src="https://img.shields.io/badge/backend-none-ff7040?style=flat-square" alt="no backend">
  <img src="https://img.shields.io/badge/multiplayer-WebRTC%20(PeerJS)-b060ff?style=flat-square" alt="webrtc">
</p>

---

## ✨ Features

- 🎮 **Classic Tetris feel** — hold, next-piece preview, ghost piece, hard/soft drop, CW/CCW rotation, T-spin detection
- 🧘 **Zen Mode** — a calm, constant-speed session for practicing placement without pressure
- 🔥 **Competitive Mode** — gravity ramps up every 5,000 points, so the pace escalates as you improve
- 🌐 **Peer-to-peer Multiplayer** — host or join a match with a short room code, powered by [PeerJS](https://peerjs.com/) (WebRTC). No accounts, no servers, no sign-up
- 🏆 **Universal** — a persistent, no-invite-code global lobby. Ready up and get thrown into a live battle royale with everyone else online; garbage targets a random alive opponent, last one standing wins
- 💥 **Garbage line battles** — clear lines to send garbage straight to your opponent's board in real time, with a live opponent board view
- 💬 **Global chat** — a serverless hub-relay chat available from any screen
- 🎨 **Four visual themes** — Frutiger Aero, Retro Classic, Synthwave, and Minimal Dark, each with its own animated background
- 🔊 **Music & SFX** with independent volume controls
- ⏸️ **Pause, restart, and quick-menu** controls baked in

## 🕹️ Controls

| Key | Action |
|---|---|
| `←` / `→` | Move piece |
| `↑` or `X` | Rotate clockwise |
| `Z` | Rotate counter-clockwise |
| `↓` (hold) | Soft drop |
| `Space` | Hard drop |
| `Left Shift` | Hold piece |
| `Esc` | Pause |
| `R` | Restart |
| `T` | Toggle global chat |

## 🚀 Getting Started

```bash
npm install
npm run tauri dev
```

This launches the native desktop app via Tauri, with Vite powering the frontend dev server.

To build a production installer:

```bash
npm run tauri build
```

### Playing multiplayer

1. One player clicks **Host** and shares the generated room code.
2. The other player clicks **Join**, enters the code, and connects.
3. The match starts once the host presses **Start** — garbage lines fly the moment someone clears rows.

### Playing Universal

1. Click **Universal** on the landing screen — you're dropped straight into the global lobby, no code needed.
2. Click **Ready Up**. Once 2+ players are ready, a round auto-starts for everyone who readied up.
3. Clearing lines sends garbage to a random opponent still alive; get topped out and you're eliminated and start spectating until the round ends.
4. Last player standing wins, and everyone lands back in the lobby for the next round.

> Universal, like Host/Join and global chat, is peer-to-peer with no dedicated backend: one client (whoever joins first) transparently becomes the relay hub for everyone else's game state, capped at 8 players since the hub is a peer's own connection, not a server. If the hub disconnects, the room reconnects and rebuilds itself, but any round in progress is lost — a known tradeoff of not running a server.

> Multiplayer, Universal, and global chat connect players directly via WebRTC — matches never touch a game server, though an internet connection is still required to reach the public PeerJS broker used for signaling.

## 🧱 Tech Stack

- **[Tauri 2](https://tauri.app/)** — native desktop shell (Rust)
- **React 19 + TypeScript** — UI
- **Tailwind CSS v4** — styling
- **[PeerJS](https://peerjs.com/)** — WebRTC signaling for multiplayer, Universal, and chat
- **Zustand** — settings/username state, persisted to local storage
- **Framer Motion** — screen transitions and micro-interactions
- **HTML5 Canvas** — board, particle effects, and animated theme backgrounds

## 📁 Project Structure

```
TetraPulse/
├── src/
│   ├── engine/       # Tetris engine, themes, particles, canvas rendering, audio
│   ├── net/          # PeerJS multiplayer session, Universal hub-relay lobby, global chat hub-relay
│   ├── store/        # Zustand stores (settings, username)
│   ├── hooks/        # Game loop + keyboard control hooks
│   └── components/   # Screens: Landing, Settings, Multiplayer Lobby, Game, Chat
├── src-tauri/        # Tauri (Rust) desktop shell
├── public/audio/     # Music & SFX
└── legacy/           # The original single-file browser version (archived)
```

## 🕰️ Legacy version

The original single-file browser build of this game lives in [`legacy/`](legacy/) and still runs standalone by opening `legacy/index.html` — no build step required.

## 🗺️ Roadmap Ideas

- [ ] Combo scoring
- [ ] Persistent leaderboards
- [ ] Custom room passwords
- [ ] Mobile/touch controls

Contributions and ideas welcome — feel free to open an issue or PR.

## 📄 License

No license has been specified yet for this project.

---

<p align="center">Made for anyone who just wants to drop some blocks. 🧩</p>
