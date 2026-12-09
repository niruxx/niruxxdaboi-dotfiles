extends Node
## Headless checks for the movement port and the netcode.
##   godot --headless res://tests/run_tests.tscn
## Exits with code 1 if any check fails.

const MAP := "res://maps/dev_playground.map"
const PLATFORM_Z := 1024.0

var _failures := 0
var _map: GameMap


func _ready() -> void:
	_map = GameMap.load_from_file(MAP)
	_check(_map != null, "map loads")
	if _map:
		_check(_map.world.brushes.size() > 0, "solid brushes: %d" % _map.world.brushes.size())
		_check(_map.triggers.brushes.size() == 3, "trigger brushes: %d" % _map.triggers.brushes.size())
		_check(_map.destinations.has("start"), "teleport destination found")
		_test_landing()
		_test_jump_height()
		_test_ground_speed()
		_test_stairs()
		_test_walkable_slope()
		_test_air_strafe()
		_test_surf()
		_test_rampbug()
		_test_bhop_prevention()
		_test_teleport_and_timer()
		_test_determinism()
	_test_map_routes()
	await _test_network()
	print("\n%s (%d failure%s)" % ["FAILED" if _failures else "ALL PASSED", _failures, "" if _failures == 1 else "s"])
	get_tree().quit(1 if _failures else 0)


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_failures += 1


func _new(mode := "csgo") -> Array:
	var cfg := MoveConfig.from_preset(mode)
	var mv := GameMovement.new(cfg, _map)
	var s := MoveState.new()
	GameMovement.teleport(s, _map.spawns[0])
	return [mv, s, cfg]


func _cmd(fwd := 0.0, side := 0.0, buttons := 0, yaw := 0.0, pitch := 0.0) -> UserCmd:
	var c := UserCmd.new()
	c.forwardmove = fwd
	c.sidemove = side
	c.buttons = buttons
	c.yaw = yaw
	c.pitch = pitch
	return c


func _run(mv: GameMovement, s: MoveState, cmd: UserCmd, ticks: int) -> void:
	for i in ticks:
		mv.player_move(s, cmd)


func _test_landing() -> void:
	print("landing")
	var t := _new()
	_run(t[0], t[1], _cmd(), 128)
	_check(t[1].on_ground, "on ground after falling onto spawn")
	# Like Source, an idle player can hover up to the 2u ground probe; StayOnGround snaps once walking.
	_run(t[0], t[1], _cmd(450), 16)
	_check(absf(t[1].origin.z - PLATFORM_Z) < 0.1, "walking snaps to the floor (z=%.3f)" % t[1].origin.z)


func _test_jump_height() -> void:
	print("jump")
	var t := _new()
	var mv: GameMovement = t[0]
	var s: MoveState = t[1]
	_run(mv, s, _cmd(), 128)
	var peak := s.origin.z
	mv.player_move(s, _cmd(0, 0, UserCmd.IN_JUMP))
	for i in 128:
		mv.player_move(s, _cmd())
		peak = maxf(peak, s.origin.z)
	var height := peak - PLATFORM_Z
	# CS:GO: sqrt(2*800*57) impulse; discrete integration lands slightly under 57.
	_check(height > 54.0 and height < 57.5, "jump height %.2f units (CS:GO ~55.8-57)" % height)
	_check(s.on_ground, "lands again")


func _test_ground_speed() -> void:
	print("ground speed")
	var t := _new()
	_run(t[0], t[1], _cmd(), 64)
	_run(t[0], t[1], _cmd(450), 128)
	var speed := Vector2(t[1].velocity.x, t[1].velocity.y).length()
	_check(absf(speed - 250.0) < 0.5, "run speed %.2f (knife 250)" % speed)
	_run(t[0], t[1], _cmd(450, 0, UserCmd.IN_SPEED), 128)
	speed = Vector2(t[1].velocity.x, t[1].velocity.y).length()
	_check(absf(speed - 130.0) < 0.5, "walk speed %.2f (250*0.52=130)" % speed)
	_run(t[0], t[1], _cmd(450, 0, UserCmd.IN_DUCK), 128)
	speed = Vector2(t[1].velocity.x, t[1].velocity.y).length()
	_check(absf(speed - 85.0) < 0.5 and t[1].ducked, "duck speed %.2f (250*0.34=85)" % speed)
	_run(t[0], t[1], _cmd(), 128)
	_check(t[1].velocity.length() < 0.01, "friction stops the player")


func _test_stairs() -> void:
	print("stairs")
	var t := _new()
	var s: MoveState = t[1]
	s.origin = Vector3(-400, 750, PLATFORM_Z + 1)
	_run(t[0], s, _cmd(), 32)
	_run(t[0], s, _cmd(450), 192)
	_check(absf(s.origin.z - (PLATFORM_Z + 72.0)) < 0.1 and s.on_ground,
		"climbs 18u steps to the top (z=%.2f)" % s.origin.z)


func _test_walkable_slope() -> void:
	print("slope")
	var t := _new()
	var s: MoveState = t[1]
	s.origin = Vector3(-700, -750, PLATFORM_Z + 1)
	_run(t[0], s, _cmd(), 32)
	var max_z := s.origin.z
	var grounded := true
	for i in 256:
		t[0].player_move(s, _cmd(450))
		max_z = maxf(max_z, s.origin.z)
		if s.origin.x > -500 and s.origin.x < -280:
			grounded = grounded and s.on_ground
	_check(max_z > PLATFORM_Z + 140.0, "walks up a 30 degree slope (peak z=%.1f)" % max_z)
	_check(grounded, "stays grounded on the slope")


## Optimal-ish strafe: hold A or D and turn so the wish direction stays just
## past 90 degrees to velocity, flipping sides every half second.
func _strafe_run(mode: String, seconds: float, start: Vector3, start_vel: Vector3) -> MoveState:
	var t := _new(mode)
	var mv: GameMovement = t[0]
	var s: MoveState = t[1]
	var cfg: MoveConfig = t[2]
	s.origin = start
	s.velocity = start_vel
	s.on_ground = false
	var yaw := rad_to_deg(atan2(start_vel.y, start_vel.x))
	var ticks := int(seconds * cfg.tickrate)
	for i in ticks:
		var right := (i / (cfg.tickrate / 2)) % 2 == 0
		var speed := Vector2(s.velocity.x, s.velocity.y).length()
		var vel_yaw := rad_to_deg(atan2(s.velocity.y, s.velocity.x))
		# Best wishdir angle: projection onto it = cap - accel (or 90 degrees if accel >= cap).
		var accel := cfg.sv_airaccelerate * cfg.player_maxspeed / cfg.tickrate
		var proj := maxf(cfg.sv_air_max_wishspeed - accel, 0.0)
		var ideal := rad_to_deg(acos(clampf(proj / maxf(speed, 1.0), -1.0, 1.0)))
		# sidemove +450 points 90 degrees right of view yaw.
		yaw = vel_yaw + (90.0 - ideal if right else -(90.0 - ideal))
		mv.player_move(s, _cmd(0, 450.0 if right else -450.0, UserCmd.IN_JUMP if mode == "bhop" else 0, yaw))
	return s


func _test_air_strafe() -> void:
	print("air strafe")
	# High above the map so we never touch anything.
	var s := _strafe_run("csgo", 1.0, Vector3(0, 0, 20000), Vector3(250, 0, 0))
	var speed := Vector2(s.velocity.x, s.velocity.y).length()
	_check(speed > 300.0, "csgo air strafing gains speed: 250 -> %.1f in 1s" % speed)
	s = _strafe_run("surf", 1.0, Vector3(0, 0, 20000), Vector3(250, 0, 0))
	var surf_speed := Vector2(s.velocity.x, s.velocity.y).length()
	_check(surf_speed > speed, "sv_airaccelerate 150 gains more: %.1f" % surf_speed)


func _test_surf() -> void:
	print("surf")
	var t := _new("surf")
	var mv: GameMovement = t[0]
	var s: MoveState = t[1]
	# Drop onto the +y side of the ramp, moving along it.
	s.origin = Vector3(1600, 300, 800)
	s.velocity = Vector3(1200, 0, 0)
	s.on_ground = false
	var touched := false
	var grounded := false
	var min_z := s.origin.z
	for i in 128:
		# Press A (strafe left, toward the ramp's peak, i.e. into the ramp) while looking along +x.
		mv.player_move(s, _cmd(0, -450.0, 0, 0.0))
		grounded = grounded or s.on_ground
		min_z = minf(min_z, s.origin.z)
		if s.origin.y < 350 and s.origin.z < 700:
			touched = true
	_check(touched, "lands on the ramp")
	_check(not grounded, "ramp is too steep to stand on (surfing, not walking)")
	_check(s.velocity.x > 1100.0, "keeps forward speed along the ramp: vx=%.1f" % s.velocity.x)
	_check(min_z > 128.0 and s.origin.x > 2600.0,
		"holding into the ramp keeps you on it (x=%.0f z=%.0f)" % [s.origin.x, s.origin.z])


## Regression: sliding on a ramp while facing into it used to hit the same
## plane twice in one move and zero the velocity (Source's "rampbug").
func _test_rampbug() -> void:
	print("rampbug")
	for pitch in [-60.0, 0.0, 60.0]:
		var t := _new("surf")
		var mv: GameMovement = t[0]
		var s: MoveState = t[1]
		s.origin = Vector3(1600, 200, 760)
		s.velocity = Vector3(600, 0, 0)
		s.on_ground = false
		var peak := 0.0
		var dead_stop := false
		for i in 256:
			var before := s.velocity.length()
			mv.player_move(s, _cmd(450, 0, 0, -45.0, pitch))
			peak = maxf(peak, s.velocity.length())
			# Ignore the fall teleport at the bottom, which stops you on purpose.
			if s.velocity.length() < 1.0 and before > 50.0 and s.teleport_count == 1:
				dead_stop = true
		_check(not dead_stop and peak > 1000.0,
			"facing into the ramp (pitch %d) gains speed instead of stopping (peak %.0f)" % [pitch, peak])


func _test_bhop_prevention() -> void:
	print("bunnyhop cap")
	var t := _new("csgo")
	var s: MoveState = t[1]
	_run(t[0], s, _cmd(), 128)
	s.velocity = Vector3(400, 0, 0)
	t[0].player_move(s, _cmd(0, 0, UserCmd.IN_JUMP))
	var speed := Vector2(s.velocity.x, s.velocity.y).length()
	_check(speed <= 275.1, "csgo caps jump speed at 1.1x maxspeed (%.1f)" % speed)
	t = _new("bhop")
	s = t[1]
	_run(t[0], s, _cmd(), 128)
	s.velocity = Vector3(400, 0, 0)
	t[0].player_move(s, _cmd(0, 0, UserCmd.IN_JUMP))
	speed = Vector2(s.velocity.x, s.velocity.y).length()
	_check(speed > 399.0, "bhop mode keeps speed on a perfect jump (%.1f)" % speed)


func _test_teleport_and_timer() -> void:
	print("triggers")
	var t := _new("surf")
	var mv: GameMovement = t[0]
	var s: MoveState = t[1]
	_run(mv, s, _cmd(), 64)
	_check(s.timer_state == MoveState.TimerState.IN_START, "in start zone at spawn")
	_run(mv, s, _cmd(450), 256)
	_check(s.timer_state == MoveState.TimerState.RUNNING and s.timer_ticks > 0,
		"timer runs after leaving the zone (%d ticks)" % s.timer_ticks)
	var count := s.teleport_count
	s.origin = Vector3(3000, 2000, -200)
	s.velocity = Vector3(0, 0, -500)
	mv.player_move(s, _cmd())
	_check(s.teleport_count == count + 1 and s.origin.distance_to(Vector3(-768, 0, 1025)) < 20.0,
		"trigger_teleport sends you back to start")


func _test_determinism() -> void:
	print("determinism")
	var a := _strafe_run("surf", 2.0, Vector3(1600, 300, 800), Vector3(900, 0, 0))
	var b := _strafe_run("surf", 2.0, Vector3(1600, 300, 800), Vector3(900, 0, 0))
	_check(a.to_array() == b.to_array(), "same input gives bit-identical state")


## Every stage of every bundled map is played start to finish by a bot
## through the real movement code (routes come from tools/generate_maps.py).
func _test_map_routes() -> void:
	print("map routes")
	var routes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/map_routes.json"))
	_check(routes.size() >= 4, "routes for %d maps" % routes.size())
	for path: String in routes:
		var game_map := GameMap.load_from_file(path)
		_check(game_map != null, "%s loads" % path.get_file())
		if game_map == null:
			continue
		var bot := RouteBot.new(game_map, routes[path].mode)
		var n := 0
		for stage: Dictionary in routes[path].stages:
			n += 1
			var result: Variant = bot.run_stage(stage)
			_check(result is String and result == "", "%s stage %d completed by bot%s" % [
				path.get_file().get_basename(), n, "" if result is String and result == "" else ": %s" % result])


func _test_network() -> void:
	print("network (loopback)")
	# Can't add siblings to the root while the main scene is still being set up.
	await get_tree().process_frame
	var port := 27999
	var server_root := Node.new()
	server_root.name = "Server"
	get_tree().root.add_child(server_root)
	get_tree().set_multiplayer(SceneMultiplayer.new(), server_root.get_path())
	var server := Game.new()
	server.name = "Game"
	server_root.add_child(server)
	_check(server.start_server(MAP, "surf", port, 4, true) == OK, "dedicated server starts")

	var client_root := Node.new()
	client_root.name = "Client"
	get_tree().root.add_child(client_root)
	get_tree().set_multiplayer(SceneMultiplayer.new(), client_root.get_path())
	var client := Game.new()
	client.name = "Game"
	client_root.add_child(client)
	_check(client.start_client("127.0.0.1", port) == OK, "client connects")

	var deadline := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		var lp := client.local_player()
		if lp and lp.has_state and server.players.size() == 1 and lp.state.on_ground:
			break
	var lp := client.local_player()
	_check(lp != null and lp.has_state, "client spawned and received its state")
	_check(server.players.size() == 1, "server sees the player")
	if lp and server.players.size() == 1:
		# Let a few hundred ticks of prediction/acks go by.
		for i in 200:
			await get_tree().physics_frame
		var sp: Player = server.players.values()[0]
		_check(lp.state.origin.distance_to(sp.state.origin) < 1.0,
			"client prediction matches server (%.3f units apart)" % lp.state.origin.distance_to(sp.state.origin))
		_check(sp.last_processed_seq > 50, "server processed client commands (seq %d)" % sp.last_processed_seq)
		_check(client.config.sv_airaccelerate == 150.0, "client received server cvars")
	client.leave()
	server.leave()
	await get_tree().process_frame
