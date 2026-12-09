<div align="center">

# 🏄 MOVEMENT<sup>+</sup>

**CS:GO-accurate Source movement. Surf, bhop and race your friends.**

[![Godot](https://img.shields.io/badge/Godot-4.7-478CBF?style=for-the-badge&logo=godotengine&logoColor=white)](https://godotengine.org)
[![Windows](https://img.shields.io/badge/Windows-supported-0078D6?style=for-the-badge&logo=windows&logoColor=white)](#-building-for-windows-and-linux)
[![Linux](https://img.shields.io/badge/Linux-supported-FCC624?style=for-the-badge&logo=linux&logoColor=black)](#-building-for-windows-and-linux)
[![Multiplayer](https://img.shields.io/badge/Multiplayer-dedicated%20%2B%20listen-4cc9f0?style=for-the-badge)](#-how-to-host-a-server)
[![Tickrate](https://img.shields.io/badge/Tickrate-128-ff9f40?style=for-the-badge)](#-game-modes)

<img src="docs/screenshots/main_menu.jpg" alt="Main menu with a flyover of the Aurora surf map" width="90%">

[🚀 Quick start](#-quick-start) •
[🗺️ Maps](#️-maps) •
[🌐 Host a server](#-how-to-host-a-server) •
[🛠️ Make maps](#️-how-to-create-maps) •
[⚙️ How it works](#️-how-it-works)

</div>

---

## ✨ Features

| | |
|---|---|
| 🏂 **Real Source movement** | A clean-room port of `CGameMovement` with CS:GO's values: air strafing, surfing, bunnyhopping, ducking and step-up all behave like CS. |
| 🧱 **Brush-based collision** | No physics engine in the loop. The player's box is swept against the map's brushes, the way Source does it, so ramps feel right. |
| 🩹 **No rampbugs** | The dead stops Source surfers know are fixed, the same way the surf fix plugins do it. |
| 🌐 **Source-style netcode** | Authoritative 128-tick server, client prediction with replay, interpolated remote players, and dedicated servers for Windows and Linux. |
| 🗺️ **TrenchBroom mapping** | Brush maps like Hammer's. Save, alt-tab, play. `.vmf` files from Hammer load too. |
| 🏁 **Timers and personal bests** | Start and finish zones, stage checkpoints, and saved best times per map. |
| 🔪 **Hands and knife** | A CS-style viewmodel that sways, bobs, tilts into strafes and dips on landing, with a knife inspect. Left-handed mode and viewmodel FOV settings are included. |
| 🎮 **Feels like a game** | Main menu with a map flyover, settings (resolution, FPS cap, rebinding…) and a pause menu. |

---

## 🚀 Quick start

1. 📥 Install [Godot 4.7.2](https://godotengine.org/download) (standard build, **not** .NET).
2. 📂 Open `project.godot` in Godot and press **F5**.
3. ▶️ Click **Play**, pick a map, and hit **Start**.

> [!TIP]
> Your CS:GO / CS2 **sensitivity carries over 1:1** (`m_yaw 0.022`), and the FOV uses CS's 4:3 measurement (90 by default), so the game feels familiar straight away.

### 🎮 Controls

| Key | Action |
|:---:|---|
| <kbd>W</kbd> <kbd>A</kbd> <kbd>S</kbd> <kbd>D</kbd> | Move / strafe |
| <kbd>Space</kbd> / 🖱️ wheel | Jump (the wheel gives one-tick jumps, like `bind mwheeldown +jump`) |
| <kbd>Ctrl</kbd> | Duck |
| <kbd>Shift</kbd> | Walk |
| <kbd>R</kbd> | Restart the run |
| <kbd>F</kbd> | 🔪 Inspect your knife (like `+lookatweapon`) |
| <kbd>Esc</kbd> | Pause menu: resume, restart, settings, leave |

All keys can be rebound in **Settings → Controls**. Video changes (resolution, window mode, FPS cap…) take effect when you press **Apply**. Settings are saved to `user://settings.cfg` and personal bests to `user://records.cfg`.

<div align="center">
<img src="docs/screenshots/map_select.jpg" alt="Map selection" width="49%">
<img src="docs/screenshots/settings.jpg" alt="Settings" width="49%">
</div>

---

## 🗺️ Maps

<div align="center">
<img src="docs/screenshots/aurora.jpg" alt="Aurora" width="32%">
<img src="docs/screenshots/cascade.jpg" alt="Cascade" width="32%">
<img src="docs/screenshots/steps.jpg" alt="Steps" width="32%">
</div>

| Map | Mode | Difficulty | What it is |
|---|:---:|:---:|---|
| 🌅 **Aurora** `surf_aurora` | 🏄 Surf | ●○○○○ | Three gentle stages to learn surfing, with a checkpoint at each stage |
| 🪜 **Steps** `bhop_steps` | 🐇 Bhop | ●○○○○ | Three stages: a straight line, a zigzag and a climb |
| 🌊 **Cascade** `surf_cascade` | 🏄 Surf | ●●●○○ | One long linear run: five ramps with four gap transfers, no checkpoints |
| 🗼 **Spire** `bhop_spire` | 🐇 Bhop | ●●●○○ | A spiral climb around a tower, with a checkpoint halfway up |
| 🧪 **Dev Playground** `dev_playground` | 🏄 Surf | Sandbox | Test area with stairs, a slope, a ramp and a bhop lane |

Every map has a start zone and a finish line. Falling off sends you back to the start of the current stage.

> [!NOTE]
> All maps are plain TrenchBroom `.map` files in [`maps/`](maps/), created by [`tools/generate_maps.py`](tools/generate_maps.py). Edit them freely, but re-running the script overwrites them. 🤖 The tests drive a surf bot and a bhop bot through **every stage of every map**, so a map that can't be finished fails the tests.

---

## 🎛️ Game modes

Each mode is a set of server cvars (`MoveConfig.PRESETS` in [`src/core/move_config.gd`](src/core/move_config.gd)). The server sends its cvars to clients when they join, so prediction always matches.

| Mode | `sv_airaccelerate` | Stamina | Bunnyhop speed cap | Autobhop |
|---|:---:|:---:|:---:|:---:|
| 🏄 `surf` | 150 | ❌ | none | ❌ |
| 🐇 `bhop` | 1000 | ❌ | none | ✅ |
| 🔫 `csgo` | 12 | ✅ | 1.1× (`sv_enablebunnyhopping 0`) | ❌ |

All modes run at **128 tick**.

---

## 🌐 How to host a server

| | 🎮 Listen server | 🖥️ Dedicated server |
|---|---|---|
| **What it is** | You play and host at the same time | A separate, windowless server process |
| **Good for** | Playing with friends | Always-on community servers, VPS/cloud, Linux boxes |
| **Stops when** | You leave the game | You stop the process |

Both use **UDP port 27015** by default. Anyone joining needs the host's IP address and port.

<details>
<summary><b>🎮 Option A: Host from the game (listen server)</b></summary>

<br>

1. Start the game and click **Multiplayer**.
2. Under **Host a game**, choose:
   - **Map**: any map in the list.
   - **Physics**: Surf, Bhop or CS:GO. This defaults to the map's own mode.
   - **Port (UDP)**: keep `27015` unless it's already in use.
   - **Max players**.
3. Click **Host game**. You spawn into the map, and the server is running.
4. Tell your friends your IP address and port:
   - 🏠 **Same network (LAN):** your local IP. Find it with `ipconfig` on Windows or `ip addr` on Linux; it looks like `192.168.x.x`.
   - 🌍 **Over the internet:** your public IP (search "what is my IP"). Also complete the port forwarding steps below.
5. Your friends click **Multiplayer**, type `IP:port` (for example `203.0.113.5:27015`) under **Join a server**, and click **Join**.

> [!WARNING]
> When you click **Leave game** in the pause menu, the server shuts down for everyone.

</details>

<details>
<summary><b>🖥️ Option B: Run a dedicated server</b></summary>

<br>

1. **Get a server build.** Use one of these:
   - 📦 **Exported build (recommended):** download `MovementPlus-server-linux` or `MovementPlus-server-windows` from the GitHub Actions artifacts. Alternatively, in Godot use **Project → Export** with the *Linux Dedicated Server* or *Windows Dedicated Server* preset (export templates must be installed).
   - 🧑‍💻 **From source:** install Godot 4.7.2 on the machine and clone this repository.
2. **Start it.** Arguments after `--` configure the server:

   ```sh
   # Linux, exported build
   ./MovementPlusServer.x86_64 --headless -- --map=res://maps/surf_aurora.map --port=27015 --max-players=32

   # Windows, exported build (PowerShell or cmd)
   MovementPlusServer.exe --headless -- --map=res://maps/bhop_steps.map --port=27015

   # From source, any OS
   godot --headless --path /path/to/MovementPlus -- --server --map=res://maps/surf_cascade.map
   ```

   | Option | Default | Meaning |
   |---|---|---|
   | `--map=` | `res://maps/surf_aurora.map` | Map to run; any file in `maps/` |
   | `--mode=` | the map's own mode | `surf`, `bhop` or `csgo` |
   | `--port=` | `27015` | UDP port to listen on |
   | `--max-players=` | `32` | Player limit |
   | `--server` | — | Only needed for non-exported (editor) runs |

3. **Check that it's running.** It prints `Server running: map=... mode=... tickrate=128 port=27015`, then a line each time a player joins or leaves.
4. **Open the port** (see below).
5. **Players join** from **Multiplayer → Join a server** with `server-ip:27015`, or launch the game with `MovementPlus -- --connect=server-ip:27015`.

🐧 **Keeping it running on Linux** with systemd: save this as `/etc/systemd/system/movementplus.service`, then run `sudo systemctl enable --now movementplus`.

```ini
[Unit]
Description=MovementPlus dedicated server
After=network-online.target

[Service]
WorkingDirectory=/opt/movementplus
ExecStart=/opt/movementplus/MovementPlusServer.x86_64 --headless -- --map=res://maps/surf_aurora.map --port=27015
Restart=on-failure
User=movementplus

[Install]
WantedBy=multi-user.target
```

To run several maps at once, start several servers on different ports (27015, 27016, …).

</details>

<details>
<summary><b>🔓 Opening the port (for players outside your network)</b></summary>

<br>

1. 🧱 **Firewall on the host machine**:
   - Windows: the first time you host, allow the game when Windows Firewall asks. Or allow it manually:
     ```
     netsh advfirewall firewall add rule name="MovementPlus" dir=in action=allow protocol=UDP localport=27015
     ```
   - Linux (ufw): `sudo ufw allow 27015/udp`
2. 📡 **Router (home hosting)**: in your router's settings, forward **UDP 27015** to the host machine's local IP.
3. ☁️ **Cloud/VPS**: allow inbound **UDP 27015** in the provider's security group or firewall.

> [!TIP]
> If friends can't connect: check that the port is **UDP** (not TCP), that the IP is the **public** one, and that every machine runs the **same version** of the game.

</details>

---

## 🛠️ How to create maps

Maps are made of **brushes** (convex blocks) in TrenchBroom, just like Hammer maps for CS. The game reads the `.map` file directly, with **no compile step**: save, switch to the game, play.

<details>
<summary><b>1️⃣ One-time setup</b></summary>

<br>

1. Install [TrenchBroom](https://trenchbroom.github.io/) (Windows, Linux and macOS).
2. Copy the folder `editor_config/trenchbroom/MovementPlus` from this repository into TrenchBroom's `games` folder:
   - 🪟 Windows: `%AppData%\TrenchBroom\games\` (paste that into Explorer's address bar)
   - 🐧 Linux: `~/.TrenchBroom/games/`
3. Open TrenchBroom. Choose **MovementPlus** in the game list, click **Open preferences…**, and set **Game Path** to this project folder (the one containing `project.godot`).
4. Restart TrenchBroom. The texture browser should now show `dev/`, `theme/` and `special/` textures, and the entity browser should list `info_player_start`, `trigger_teleport` and so on.

</details>

<details>
<summary><b>2️⃣ Start a map</b></summary>

<br>

1. **File → New Map**, choose **MovementPlus** and the **Valve** format.
2. Save it into the project's `maps/` folder with a prefix that says what it is, for example `maps/surf_mymap.map` or `maps/bhop_mymap.map`.
3. Select the worldspawn (click empty space, then open the **Entity** tab) and fill in the menu info:

   | Key | Example | Meaning |
   |---|---|---|
   | `message` | `My Map` | Title in the menu |
   | `_mode` | `surf` | Default physics: `surf`, `bhop` or `csgo` |
   | `_difficulty` | `2` | 1 (easy) to 5 (hard), 0 for a sandbox |
   | `_sky` | `sunset` | Lighting: `day`, `sunset`, `dusk` or `night` |
   | `_author` | your name | |
   | `_description` | one sentence | Shown on the map card |

</details>

<details>
<summary><b>3️⃣ Build the level</b></summary>

<br>

- 📏 **Scale:** 1 unit = 1 inch, the same as CS. The player is 32 wide and 72 tall (54 ducked). Steps up to 18 units can be walked up. A standing jump is about 57 units high and covers about 190 units at 250 u/s.
- 🟫 **Floors and platforms:** draw boxes with the brush tool. Use `theme/platform`, `theme/wall` and the other textures, or add your own PNGs (see step 6).
- 🏄 **Surf ramps** are triangular prisms whose sloped sides are **steeper than about 45.6°**. Anything shallower is walkable ground, so you'd stand on it instead of surfing. A good ramp is 512 to 704 units from peak to base and 1024 to 1536 wide. To make one: draw a box, then use the clip tool (<kbd>C</kbd>) to cut it into a wedge (or a peak). Ramps that slope gently downward along their length build speed.
- ↘️ **Ramp-to-ramp transfers:** the next ramp's peak must sit well below where players leave the previous ramp. Players fall about 150 to 300 units while crossing a 400 to 600 unit gap, and if the next ramp is too high they hit its front edge.
- 🐇 **Bhop blocks:** start with gaps of 200 to 250 units between block centers, and widen them as players gain speed.
- 👻 **Invisible walls:** use the `special/clip` texture on a brush.
- 🌿 **Decoration that players pass through:** select the brushes and **Right-click → Create Brush Entity → func_illusionary**.

</details>

<details>
<summary><b>4️⃣ Add the gameplay entities</b></summary>

<br>

| Entity | How to place it |
|---|---|
| 🟢 `info_player_start` | Point entity where players spawn. Set `angle` to the direction they face (0 = +X). For surf, `angles` `"20 0 0"` makes players spawn looking down at the ramp. |
| ⏱️ `trigger_timer_start` | Brush entity covering the spawn area. The timer starts when you leave it. |
| 🏁 `trigger_timer_end` | Brush entity across the finish line. |
| 📍 `info_teleport_destination` | Point entity with a `targetname` (for example `stage2`). |
| 🌀 `trigger_teleport` | Brush entity with `target` set to a destination's `targetname`. Use one under the map to catch falls, and one at the end of each stage to send players to the next stage. |

To make a brush entity, draw a brush, give it the `special/trigger` texture, then **Right-click → Create Brush Entity →** the entity type. Triggers are invisible in game.

A **staged map** has, for each stage: a start room with an `info_teleport_destination`, a fall `trigger_teleport` under the stage targeting that stage's destination, and an end `trigger_teleport` targeting the next stage. The last stage ends in a `trigger_timer_end`.

> [!TIP]
> Open `maps/surf_aurora.map` in TrenchBroom to see a complete example.

</details>

<details>
<summary><b>5️⃣ Test it</b></summary>

<br>

1. 💾 Save in TrenchBroom (<kbd>Ctrl</kbd>+<kbd>S</kbd>).
2. 🔄 Switch to the Godot editor so it re-imports the map (this takes a second), then press <kbd>F5</kbd>.
3. ▶️ Your map is listed under **Play**. Pick it and click **Start**.
4. 🔁 Repeat steps 1 to 3 after each change. Press <kbd>R</kbd> in game to restart the run.

| 😵 Symptom | 🔧 Fix |
|---|---|
| Map isn't in the list | Make sure it's saved in `maps/` with a `.map` extension, then refocus the Godot editor. |
| You fall through the world at spawn | `info_player_start` is inside or below a brush; move it up so it sits just above the floor. |
| You can stand on a "surf" ramp | The ramp is too shallow; make it steeper than 45.6°. |
| Stopped dead by a ramp's front edge | The ramp starts too high after a gap; lower it. |
| Missing textures (checkerboard) | The texture name in TrenchBroom must match a PNG under `textures/`. |

</details>

<details>
<summary><b>6️⃣ Custom textures, updating the editor config, Hammer users</b></summary>

<br>

🎨 **Custom textures:** put PNG files in a folder under `textures/`, for example `textures/mymap/floor.png` (128×128 or 256×256 work well). They appear in TrenchBroom's texture browser as `mymap/floor`. Godot imports them automatically the next time the editor has focus.

🔄 **Updating the TrenchBroom config:** if you change entity definitions or the TrenchBroom config, regenerate everything:

```sh
godot --headless --import
godot --headless -s res://tools/setup_editor_config.gd
```

Then copy `editor_config/trenchbroom/MovementPlus` into TrenchBroom's `games` folder again.

🔨 **Hammer users:** `.vmf` files saved into `maps/` load as well, including CS-style entities such as `info_player_counterterrorist` and `trigger_teleport`. Displacements and Source materials (VMT/VTF) aren't supported; textures resolve by name to PNGs under `textures/`.

</details>

---

## ⚙️ How it works

```
📁 src/core/           Deterministic simulation (Source space: Z up, inches)
   game_movement.gd      Port of CGameMovement: FullWalkMove, AirAccelerate, TryPlayerMove, StepMove…
   brush_world.gd        Box sweeps against convex brushes with bevel planes (like CM_BoxTrace)
   game_map.gd           Reads .map/.vmf into collision brushes, triggers, spawns and menu info
   move_config.gd        Cvars and mode presets
   move_state.gd         Per-player simulated state
   user_cmd.gd           One tick of input (like CUserCmd)
📁 src/game/
   game.gd               Server tick, snapshots, client prediction and reconciliation, interpolation
   player.gd             Rendering and per-player network bookkeeping
   input_sampler.gd      Keyboard and mouse to UserCmd
   map_environment.gd    Sky, sun and fog presets
   viewmodel.gd          First-person hands and knife: sway, bob, inspect
   records.gd            Personal bests
📁 src/ui/             Main menu with map flyover, settings, HUD, pause menu, UI theme
📁 tools/              Map generator, TrenchBroom config generator
📁 tests/              Test suite and route bots
📁 addons/func_godot/  Map importer used for visuals and parsing (MIT)
```

- 🏃 **Movement** is a clean-room reimplementation of Source's walking and air code, using CS:GO's values: accelerate 5.5, friction 5.2, stopspeed 80, gravity 800, jump impulse 301.993, air wishspeed cap 30, 18-unit steps, per-axis 3500 velocity clamp, ducking that tucks your legs up in mid-air, and duck speed ×0.34 / walk speed ×0.52.
- 🧱 **Collision** doesn't use the physics engine. The player's box is swept against the map's brushes using Source's `DIST_EPSILON` and its edge bevels, which is what makes surf ramps behave like they do in CS.
- 📡 **Netcode** follows the Source model:
  - The server is authoritative and runs a fixed tick.
  - Clients send each tick's input, repeating the last few commands so a lost packet costs nothing.
  - Clients predict their own movement and replay unacknowledged commands when the server disagrees.
  - Other players are interpolated 100 ms in the past.
  - The server limits how many commands a client can catch up at once (like `sv_maxusrcmdprocessticks`), which stops speedhacking.

<details>
<summary><b>📝 Known differences from CS:GO</b></summary>

<br>

- **Stamina:** the numbers come from CS:GO's cvars, but the exact formula is an approximation. It only affects `csgo` mode; surf and bhop turn stamina off.
- **Surface friction:** per-material friction isn't modeled; every surface behaves like default concrete.
- **Not implemented yet:** ladders, water, moving platforms (`func_door` and similar), player-vs-player collision (surf and bhop servers usually turn it off anyway), and audio.
- **Ramp bugs are fixed on purpose.** In Source, sliding on a ramp can hit the same plane twice in one move because of rounding. The engine then mistakes it for a crease between two walls and zeroes your velocity: the dead stop surfers know as a rampbug. Like the surf fix plugins (momsurffix and similar), `TryPlayerMove` pushes you back out off a plane it has already hit instead of stopping you (see `_try_player_move` in [`src/core/game_movement.gd`](src/core/game_movement.gd)).

</details>

---

## 🧪 Tests

```sh
godot --headless --import
godot --headless res://tests/run_tests.tscn
```

| ✅ Covered | |
|---|---|
| 📐 Movement numbers | Jump height (56.8), run / walk / duck speeds (250 / 130 / 85), stairs, slopes |
| 🏄 Air and surf | Air-strafe speed gain, surfing, rampbug regression, the bunnyhop speed cap |
| 🏁 Gameplay | Triggers, teleports, the run timer, determinism |
| 🤖 Maps | Bots complete every stage of every bundled map |
| 🌐 Netcode | A real ENet server/client loopback that checks the client's prediction matches the server |

---

## 📦 Building for Windows and Linux

Install export templates in Godot (**Editor → Manage Export Templates**), then use **Project → Export**. These presets are included:

| Preset | Output |
|---|---|
| 🪟 Windows Desktop | `build/windows/MovementPlus.exe` |
| 🐧 Linux | `build/linux/MovementPlus.x86_64` |
| 🖥️ Linux Dedicated Server | `build/server/MovementPlusServer.x86_64` |
| 🖥️ Windows Dedicated Server | `build/server-windows/MovementPlusServer.exe` |

🤖 On every push, GitHub Actions ([`.github/workflows/build.yml`](.github/workflows/build.yml)) runs the tests on Linux and uploads all four builds as artifacts.

<div align="center">

---

Made with 🧡 in Godot · Movement inspired by Valve's Source engine (not affiliated with Valve)

</div>
