class_name RouteBot
extends RefCounted
## Simple input bots that play a map stage through the real movement code.
## Used by the tests to prove every bundled map can be completed.
##
## Routes come from tests/map_routes.json, written by tools/generate_maps.py.

const MAX_SECONDS := 60.0

var map: GameMap
var first_jump_done := false
var movement: GameMovement
var cfg: MoveConfig


func _init(game_map: GameMap, mode: String) -> void:
	map = game_map
	cfg = MoveConfig.from_preset(mode)
	movement = GameMovement.new(cfg, map)


## Plays one stage from its start. Returns "" on success or a failure reason.
func run_stage(stage: Dictionary) -> String:
	var state := MoveState.new()
	GameMovement.teleport(state, map.destinations[stage.dest])
	var start_teleports := state.teleport_count
	# Pretend the run timer is going so reaching trigger_timer_end is observable.
	state.timer_state = MoveState.TimerState.RUNNING
	first_jump_done = false
	var waypoint := 0
	var best_progress := 0
	var start := state.origin
	var forward := Vector3(cos(deg_to_rad(stage.yaw)), sin(deg_to_rad(stage.yaw)), 0.0)
	var furthest := 0.0
	for tick in int(MAX_SECONDS * cfg.tickrate):
		var cmd: UserCmd
		if stage.has("waypoints"):
			var w: Array = stage.waypoints
			while waypoint < w.size() - 1 and _reached(state, _vec(w[waypoint]), _vec(w[waypoint + 1])):
				waypoint += 1
			best_progress = maxi(best_progress, waypoint)
			cmd = _bhop_cmd(state, _vec(w[waypoint]))
		else:
			cmd = _surf_cmd(state, stage)
		movement.player_move(state, cmd)
		furthest = maxf(furthest, (state.origin - start).dot(forward))

		if state.timer_state == MoveState.TimerState.FINISHED:
			return "" if stage.next == "finish" else "finished the map from a middle stage"
		if state.teleport_count != start_teleports:
			if stage.next != "finish" and state.origin.distance_to(map.destinations[stage.next].origin) < 64.0:
				return ""
			return "fell (waypoint %d, got %.0f units along)" % [best_progress, furthest]
	return "timed out at %s (waypoint %d)" % [state.origin.snapped(Vector3.ONE), best_progress]


func _surf_cmd(s: MoveState, stage: Dictionary) -> UserCmd:
	var cmd := UserCmd.new()
	cmd.yaw = stage.yaw
	if s.on_ground:
		cmd.forwardmove = UserCmd.MAX_MOVE
		return cmd
	# Hold into the ramp only while sinking faster than the ramp itself drops,
	# so the bot rides mid-ramp and turns height into speed.
	var hspeed := Vector2(s.velocity.x, s.velocity.y).length()
	var target_vz := -hspeed * float(stage.drop_ratio) - 60.0
	if s.velocity.z < target_vz:
		cmd.sidemove = -UserCmd.MAX_MOVE if stage.side == "left" else UserCmd.MAX_MOVE
	return cmd


func _bhop_cmd(s: MoveState, target: Vector3) -> UserCmd:
	var cmd := UserCmd.new()
	var to_target := Vector2(target.x - s.origin.x, target.y - s.origin.y)
	var desired := rad_to_deg(to_target.angle())
	var hvel := Vector2(s.velocity.x, s.velocity.y)
	var speed := hvel.length()
	# Like a player: on the start floor, run up and jump at the right moment;
	# after that, jump on every landing.
	var jump_reach := speed * _airtime(target.z - s.origin.z, cfg.sv_jump_impulse)
	if not first_jump_done:
		if not s.on_ground or to_target.length() > jump_reach + 32.0:
			cmd.yaw = desired
			cmd.forwardmove = UserCmd.MAX_MOVE
			return cmd
		first_jump_done = true
	cmd.buttons = UserCmd.IN_JUMP
	if s.on_ground or speed < 1.0:
		cmd.yaw = desired
		cmd.forwardmove = UserCmd.MAX_MOVE
		return cmd

	# Speed needed to land on the target with one jump from here.
	var airtime := _airtime(target.z - s.origin.z, s.velocity.z)
	var needed := to_target.length() / maxf(airtime, 0.1)
	var heading := rad_to_deg(hvel.angle())
	var turn := wrapf(desired - heading, -180.0, 180.0)
	# Strafing turns toward the side we strafe on. The wish direction's angle
	# to velocity sets what happens to speed: projection 0 gains the most,
	# projection -30 turns without changing speed, below that bleeds speed.
	var side := 1.0 if turn > 0.0 else -1.0
	var projection := -30.0
	var error := speed - needed
	if error < -10.0:
		projection = 0.0
	elif error > 10.0:
		projection = -50.0
	elif absf(turn) < 2.0:
		return cmd
	var offset := rad_to_deg(acos(clampf(projection / speed, -1.0, 1.0)))
	# sidemove left (negative) pushes toward yaw + 90.
	var wish := heading + side * offset
	cmd.yaw = wish - side * 90.0
	cmd.sidemove = -side * UserCmd.MAX_MOVE
	return cmd


## Seconds until the player's feet come back down to height dz (relative).
func _airtime(dz: float, vz: float) -> float:
	var g := cfg.sv_gravity
	var disc := vz * vz - 2.0 * g * dz
	if disc < 0.0:
		return 0.1
	return (vz + sqrt(disc)) / g


## True once the player is past this waypoint, heading for the next one.
static func _reached(s: MoveState, current: Vector3, next: Vector3) -> bool:
	var seg := Vector2(next.x - current.x, next.y - current.y)
	var rel := Vector2(s.origin.x - current.x, s.origin.y - current.y)
	return absf(s.origin.z - current.z) < 4.0 and (rel.length() < 48.0 or rel.dot(seg) > 0.0)


static func _vec(v: Variant) -> Vector3:
	return Vector3(v[0], v[1], v[2])
