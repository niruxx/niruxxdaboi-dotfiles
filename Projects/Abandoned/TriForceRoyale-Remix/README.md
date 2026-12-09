<div align="center">

# ⚔️ Triforce Royale

### A top-down, Zelda-style 2D action-adventure built from scratch in Java

*Explore Tiled-authored dungeons, cut through soldiers and armos, bomb your way past walls, and take down the boss — solo or with a friend over the network.*

<br>

![Java](https://img.shields.io/badge/Java-11%2B-ED8B00?style=for-the-badge&logo=openjdk&logoColor=white)
![Swing](https://img.shields.io/badge/UI-Java%20Swing%2FAWT-007396?style=for-the-badge&logo=java&logoColor=white)
![Tiled](https://img.shields.io/badge/Maps-Tiled%20TMX-F58220?style=for-the-badge)
![Multiplayer](https://img.shields.io/badge/Co--op-Online%20Relay-4c1?style=for-the-badge)
![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20macOS%20%7C%20Linux-lightgrey?style=for-the-badge)

</div>

---

## 📖 What is Triforce Royale?

Triforce Royale is a hand-built 2D action-adventure game in the classic top-down *Legend of Zelda* mold. There's no game engine underneath — the rendering loop, physics, collision, map loading, combat, audio, and networking are all written directly in Java on top of Swing/AWT.

The world is made of interconnected rooms authored in **[Tiled](https://www.mapeditor.org/)** (`.tmx` maps). You walk between them through doorways, fight enemies room-by-room, collect rupees and hearts, manage bombs and arrows, and work your way to a boss encounter. A second player can join over the internet for co-op via a lightweight relay server.

---

## ✨ Features

| Category | What's in the game |
|---|---|
| 🗺️ **World** | 6 interconnected rooms loaded from Tiled `.tmx` maps — `link_house`, `hyrule`, `forest_scene`, `battle_scene`, `hiddenpath`, `kerker` — with doorway transitions, collision layers, and object-defined spawns/exits |
| ⚔️ **Combat** | Directional **sword** attacks, throwable **bombs** with radial explosion damage, and a **bow & arrows** ranged weapon |
| 👾 **Enemies** | Blue soldiers, white soldiers, dormant **Armos** statues that wake when approached, and a **Boss** fight that triggers the win state |
| 💎 **Pickups** | Rupees, hearts (healing), bomb ammo, arrow ammo, and fairies |
| 🌿 **Interactables** | Cuttable bushes that can hide pickups |
| ❤️ **HUD** | Live health hearts, rupee counter, and bomb / arrow ammo readouts |
| 🎬 **Game states** | Custom title screen, controls page, settings, multiplayer menus, pause, game-over, and a win fanfare |
| 🔊 **Audio** | MP3 music and sound effects (sword slashes, bombs, pickups, enemy hits, boss BGM, fanfare) via **JLayer** |
| 🖥️ **Rendering** | Active rendering with `Canvas` + `BufferStrategy` for **uncapped / high-refresh-rate** display, decoupled from a fixed-step game-logic loop; resizable window and fullscreen support |
| 🌐 **Multiplayer** | Online **co-op** via host/join room codes through a central relay server (see below) |
| ⚙️ **Config** | Networking configured in `config.conf`; audio/fullscreen preferences persisted in `config.properties` |

---

## 🎮 Controls

| Action | Keys |
|---|---|
| Move | `W` `A` `S` `D` or **Arrow keys** |
| Attack (sword) | `J` |
| Bomb | `K` |
| Bow / Arrow | `L` |
| Pause | `P` |
| Confirm / Select | `Enter` |
| Back / Quit | `Esc` |

Menu navigation uses the movement keys (up/down) plus `Enter` to confirm.

---

## 🚀 Getting Started in VS Code

### 1. Install the prerequisites

- **[Java Development Kit (JDK) 11 or newer](https://adoptium.net/)** — make sure `java` and `javac` are on your `PATH` (`java -version` should work in a terminal).
- **[Visual Studio Code](https://code.visualstudio.com/)**

### 2. Install the Java extension

This repo already recommends the extension it needs. When you open the project folder in VS Code, you'll be prompted to install the recommended extension — click **Install**. Or install it manually:

> **[Extension Pack for Java](https://marketplace.visualstudio.com/items?itemName=vscjava.vscode-java-pack)** — extension ID: `vscjava.vscode-java-pack`

This pack bundles the Language Support, Debugger, Project Manager, Test Runner, and Maven/Gradle tooling for Java.

<details>
<summary>📦 How the project is wired for VS Code</summary>

The workspace is pre-configured — no manual setup needed:

- **`.vscode/extensions.json`** recommends the Java Extension Pack.
- **`.vscode/settings.json`** points the Java tooling at the right folders:
  ```json
  {
      "java.project.sourcePaths": ["src"],
      "java.project.outputPath": "bin",
      "java.project.referencedLibraries": ["lib/**/*.jar"]
  }
  ```
  This puts source in `src/`, compiled classes in `bin/`, and automatically adds the bundled **JLayer** MP3 library (`lib/jlayer-1.0.1.jar`) to the classpath.
- **`.vscode/launch.json`** provides ready-to-run launch configurations (see below).

</details>

### 3. Run it

Open the folder in VS Code, then either:

- Press **`F5`**, or
- Open the **Run and Debug** panel (`Ctrl+Shift+D`) and pick a configuration:
  - **`Launch Main`** — starts the game (GUI).
  - **`Host Multiplayer Relay Server`** — starts *only* the relay server, no game window (equivalent to the `-host` flag).

> ⚠️ Run the game from the **project root**. Assets (images, maps, sounds) are loaded from `src/images/`, `src/maps/`, and `src/sounds/` using relative paths, so the working directory must be the repo root.

---

## 🛠️ Compile & Run from the Command Line

No build system is required — it's plain `javac`. The only dependency is the bundled JLayer jar in `lib/`.

> On **Windows** the classpath separator is `;`. On **macOS / Linux** use `:`.

<details open>
<summary><b>Windows (PowerShell / cmd)</b></summary>

```powershell
# 1. Compile every source file into bin/
javac -cp "lib/jlayer-1.0.1.jar" -d bin (Get-ChildItem -Recurse src -Filter *.java).FullName

# 2. Run the game
java -cp "bin;lib/jlayer-1.0.1.jar" Main
```
</details>

<details>
<summary><b>macOS / Linux (bash)</b></summary>

```bash
# 1. Compile every source file into bin/
javac -cp "lib/jlayer-1.0.1.jar" -d bin $(find src -name "*.java")

# 2. Run the game
java -cp "bin:lib/jlayer-1.0.1.jar" Main
```
</details>

---

## 🌐 Multiplayer & the `-host` Flag

Triforce Royale uses a small, "dumb" **relay server** that pairs two players by a short room code and pipes game state between them. You don't host from inside the game menu — instead, one machine runs the server, and every player's client connects to it.

### 1. Configure the server address — `config.conf`

Every player points their game at the same relay server via `config.conf` in the project root (auto-created with defaults on first run):

```ini
# Triforce Royale multiplayer relay server.
host=localhost
port=5050
```

Set `host`/`port` to wherever the relay server is reachable (e.g. a LAN IP, or a public IP / domain for internet play).

### 2. Start the relay server with `-host`

The **same program** doubles as the server. Launch it with the `-host` flag and it runs *only* the relay server — no game window:

```bash
# Windows
java -cp "bin;lib/jlayer-1.0.1.jar" Main -host

# macOS / Linux
java -cp "bin:lib/jlayer-1.0.1.jar" Main -host
```

It reads the port from `config.conf` and starts listening. In VS Code, the **`Host Multiplayer Relay Server`** launch config does the same thing.

### 3. Play

1. Start the relay server (`-host`) on one reachable machine.
2. Make sure every player's `config.conf` points at that server.
3. Launch the game normally → **Multiplayer**:
   - **Host Game** → you get a room code to share.
   - **Join Game** → enter your friend's code to connect.

> The session is **host-authoritative**: one client owns enemies, pickups, bushes, and combat resolution, while the other simulates its own movement locally and mirrors the host's world snapshots.

---

## 🗂️ Project Structure

```
TriforceRoyale/
├── src/
│   ├── Main.java              # Entry point — GUI mode, or -host relay-server mode
│   ├── entity/                # Player, Enemy, Bomb, Bush, Pickup, Projectile, Entity
│   ├── game/                  # GamePanel (game loop), Config, GameState, KeyHandler,
│   │                          #   Assets, SoundManager, GameConfig
│   ├── net/                   # NetworkClient, RelayServer, NetworkSettings
│   ├── world/                 # TmxLoader, TiledMap, Room, World, Exit, Direction
│   ├── images/                # Sprite sheets & backgrounds
│   ├── maps/                  # Tiled .tmx room maps
│   ├── tilesets/              # Tileset images for the maps
│   └── sounds/                # MP3 music & SFX
├── lib/
│   └── jlayer-1.0.1.jar       # MP3 playback library
├── tools/
│   └── MapGenerator.java      # Map authoring helper
├── config.conf               # Multiplayer relay server address (host/port)
├── config.properties         # Persisted audio / fullscreen preferences (created at runtime)
└── .vscode/                   # Recommended extensions, launch configs, project settings
```

---

## ⚙️ Tech Stack

- **Language:** Java (Swing / AWT — no external game engine)
- **Rendering:** Active rendering via `Canvas` + `BufferStrategy`, fixed-step logic loop decoupled from an uncapped draw loop
- **Maps:** [Tiled](https://www.mapeditor.org/) `.tmx` / `.tsx` (custom DOM-based loader)
- **Audio:** [JLayer](http://www.javazoom.net/javalayer/javalayer.html) for MP3 music & SFX
- **Networking:** Raw TCP sockets with a line-based relay server (host/join room codes)

---

<div align="center">

*Grab the Triforce. Save the realm. Bring a friend.* ⚔️✨

</div>
