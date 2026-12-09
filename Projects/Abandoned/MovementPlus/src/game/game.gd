class_name Game
extends Node3D
## Runs one match: loads the map, owns the players and steps the fixed-tick
## simulation.
##
## Networking follows Source's model:
## - The server is authoritative. Each tick it runs every player's queued
##   UserCmds through GameMovement and broadcasts snapshots.
## - The owning client runs the same GameMovement immediately (prediction).
##   When a snapshot disagrees with what it predicted for that command, it
##   rewinds to the server state and replays the unacknowledged commands.
## - Other players are drawn slightly in the past, interpolated between snapshots.
##
## The node is named "Game" on every peer so RPCs resolve to the same path.

signal ended(reason: String)
## The map is loaded and the local player can start playing.
signal loaded

## Each packet repeats this many recent commands so a lost packet costs nothing.
const CMD_REDUNDANCY := 4
## Like sv_maxusrcmdprocessticks: how many queued commands may catch up at once.
const MAX_CMD_BUDGET := 8
const MAX_QUEUED_CMDS := 32
const MAX_PENDING_CMDS := 256
const SNAPSHOT_INTERVAL := 2
## How far in the past remote players are drawn (like cl_interp 0.1).
const INTERP_TIME := 0.1

var config: MoveConfig
var map: GameMap
var movement: GameMovement
var mode := ""
var tick := 0
var dedicated := false
var players := {}

var _hud: Hud
var _sun: DirectionalLight3D
var _render_tick := 0.0
var _latest_snapshot_tick := 0


func start_server(map_path: String, mode_name: String, port: int, max_players: int, is_dedicated: bool) -> Error:
	mode = mode_name
	dedicated = is_dedicated
	config = MoveConfig.from_preset(mode)
	if port > 0:
		var peer := ENetMultiplayerPeer.new()
		var err := peer.create_server(port, max_players)
		if err != OK:
			return err
		multiplayer.multiplayer_peer = peer
	else:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

	if not _load_map(map_path):
		return ERR_CANT_OPEN
	if not dedicated:
		_add_player(multiplayer.get_unique_id(), Settings.player_name)
	print("Server running: map=%s mode=%s tickrate=%d port=%d" % [map_path, mode, config.tickrate, port])
	return OK


func start_client(address: String, port: int) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	multiplayer.connection_failed.connect(_end.bind("Could not connect to %s:%d" % [address, port]))
	multiplayer.server_disconnected.connect(_end.bind("Disconnected from server"))
	return OK


func leave() -> void:
	_end("")


func _end(reason: String) -> void:
	# Stop ticking (and the HUD) right away; the owner frees this node.
	process_mode = Node.PROCESS_MODE_DISABLED
	multiplayer.multiplayer_peer = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ended.emit(reason)


func _exit_tree() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()


func local_player() -> Player:
	return players.get(multiplayer.get_unique_id())


#region Setup

func _load_map(map_path: String) -> bool:
	map = GameMap.load_from_file(map_path)
	if map == null:
		return false
	movement = GameMovement.new(config, map)
	Engine.physics_ticks_per_second = config.tickrate

	if not dedicated:
		GameMap.build_visuals(map_path, self)
		var environment := MapEnvironment.build(map.info.get("sky", "day"), Settings.shadows)
		add_child(environment)
		_sun = environment.get_node("Sun")
		Settings.changed.connect(_on_settings_changed)
		_hud = Hud.new()
		_hud.game = self
		add_child(_hud)
	loaded.emit.call_deferred()
	return true


func _on_settings_changed() -> void:
	_sun.shadow_enabled = Settings.shadows


func _add_player(id: int, player_name: String) -> Player:
	var is_server := multiplayer.is_server()
	var is_local := id == multiplayer.get_unique_id()
	var player := Player.new()
	player.setup(id, player_name, is_local, not is_server and not is_local)
	add_child(player)
	players[id] = player
	if is_server:
		GameMovement.teleport(player.state, map.spawns[(players.size() - 1) % map.spawns.size()])
		player.has_state = true
		player.reset_render()
		print("%s joined (id %d)" % [player_name, id])
	if player.is_local and _hud:
		_hud.player = player
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return player


func _remove_player(id: int) -> void:
	var player: Player = players.get(id)
	if player:
		print("%s left (id %d)" % [player.display_name, id])
		players.erase(id)
		player.queue_free()


static func _sanitize_name(raw: String) -> String:
	var clean := raw.strip_edges().strip_escapes().left(32)
	return clean if not clean.is_empty() else "Player"

#endregion


#region Connection RPCs

func _on_peer_connected(id: int) -> void:
	var roster := {}
	for p: Player in players.values():
		roster[p.peer_id] = p.display_name
	_welcome.rpc_id(id, map.path, mode, config.to_dict(), tick, roster)


func _on_peer_disconnected(id: int) -> void:
	_remove_player(id)
	_player_left.rpc(id)


@rpc("authority", "call_remote", "reliable")
func _welcome(map_path: String, mode_name: String, cvars: Dictionary, server_tick: int, roster: Dictionary) -> void:
	mode = mode_name
	config = MoveConfig.new()
	config.apply(cvars)
	if not _load_map(map_path):
		_end("Missing map: %s" % map_path)
		return
	tick = server_tick
	_render_tick = server_tick
	for id in roster:
		_add_player(id, roster[id])
	_client_ready.rpc_id(1, Settings.player_name)


@rpc("any_peer", "call_remote", "reliable")
func _client_ready(player_name: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if players.has(id):
		return
	player_name = _sanitize_name(player_name)
	_add_player(id, player_name)
	_player_joined.rpc(id, player_name)


@rpc("authority", "call_remote", "reliable")
func _player_joined(id: int, player_name: String) -> void:
	if map and not players.has(id):
		_add_player(id, player_name)


@rpc("authority", "call_remote", "reliable")
func _player_left(id: int) -> void:
	_remove_player(id)

#endregion


#region Simulation

func _physics_process(_delta: float) -> void:
	if map == null:
		return
	tick += 1
	if multiplayer.is_server():
		_server_tick()
	else:
		_client_tick()


func _server_tick() -> void:
	for player: Player in players.values():
		if player.is_local:
			player.cmd_queue.append(player.sampler.build_cmd(player.next_seq))
			player.next_seq += 1
		player.cmd_budget = mini(player.cmd_budget + 1, MAX_CMD_BUDGET)
		while player.cmd_budget > 0 and not player.cmd_queue.is_empty():
			var cmd: UserCmd = player.cmd_queue.pop_front()
			movement.player_move(player.state, cmd)
			player.last_processed_seq = cmd.seq
			player.last_pitch = cmd.pitch
			player.last_yaw = cmd.yaw
			player.cmd_budget -= 1
		player.after_tick()

	if tick % SNAPSHOT_INTERVAL == 0 and not multiplayer.get_peers().is_empty():
		var entries := []
		for player: Player in players.values():
			entries.append([player.peer_id, player.last_processed_seq, player.state.to_array(),
				player.last_pitch, player.last_yaw])
		_receive_snapshot.rpc(tick, entries)


func _client_tick() -> void:
	var player := local_player()
	if player == null or not player.has_state:
		return
	var cmd := player.sampler.build_cmd(player.next_seq)
	player.next_seq += 1
	movement.player_move(player.state, cmd)
	player.pending.append(cmd)
	player.predicted[cmd.seq] = player.state.copy()
	if player.pending.size() > MAX_PENDING_CMDS:
		player.predicted.erase(player.pending.pop_front().seq)
	player.after_tick()

	var packed := []
	for c in player.pending.slice(-CMD_REDUNDANCY):
		packed.append(c.to_array())
	_receive_cmds.rpc_id(1, packed)


@rpc("any_peer", "call_remote", "unreliable")
func _receive_cmds(packed: Array) -> void:
	if not multiplayer.is_server():
		return
	var player: Player = players.get(multiplayer.get_remote_sender_id())
	if player == null:
		return
	for data in packed:
		if not data is Array:
			continue
		var cmd := UserCmd.from_array(data)
		if cmd == null or cmd.seq <= player.last_received_seq:
			continue
		player.last_received_seq = cmd.seq
		if player.cmd_queue.size() < MAX_QUEUED_CMDS:
			player.cmd_queue.append(cmd)


@rpc("authority", "call_remote", "unreliable")
func _receive_snapshot(server_tick: int, entries: Array) -> void:
	if map == null or server_tick <= _latest_snapshot_tick:
		return
	_latest_snapshot_tick = server_tick
	for entry in entries:
		var player: Player = players.get(entry[0])
		if player == null:
			continue
		var server_state := MoveState.new()
		server_state.from_array(entry[2])
		if player.is_local:
			_reconcile(player, entry[1], server_state)
		else:
			player.push_snapshot(server_tick, server_state, entry[3], entry[4])


func _reconcile(player: Player, ack: int, server_state: MoveState) -> void:
	if not player.has_state:
		player.state = server_state
		player.has_state = true
		player.reset_render()
		return

	while not player.pending.is_empty() and player.pending[0].seq <= ack:
		player.pending.pop_front()
	for seq in player.predicted.keys():
		if seq < ack:
			player.predicted.erase(seq)

	var prediction: MoveState = player.predicted.get(ack)
	if prediction and prediction.matches(server_state):
		return

	# Misprediction: rewind to the server's state and replay unacknowledged input.
	var old_origin := player.state.origin
	player.state = server_state
	for cmd in player.pending:
		movement.player_move(player.state, cmd)
		player.predicted[cmd.seq] = player.state.copy()
	player.corrected_from(old_origin)


func _process(delta: float) -> void:
	if map == null or multiplayer.is_server() or config == null:
		return
	# Remote players are drawn INTERP_TIME behind the newest snapshot.
	var target := _latest_snapshot_tick - INTERP_TIME * config.tickrate
	_render_tick += delta * config.tickrate
	if absf(target - _render_tick) > config.tickrate * 0.5:
		_render_tick = target
	else:
		_render_tick += (target - _render_tick) * minf(delta * 4.0, 1.0)
	for player: Player in players.values():
		if not player.is_local:
			player.render_at(_render_tick)

#endregion
