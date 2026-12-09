class_name GameMovement
extends RefCounted
## A clean-room port of Source's CGameMovement walking code, tuned to CS:GO.
##
## Function names follow Source (FullWalkMove, AirAccelerate, TryPlayerMove...)
## so behavior can be compared against public documentation of the original.
## Everything is in Source space: Z up, Hammer units, one call per tick.
##
## This exact code runs on the server (authoritative) and on the client
## (prediction), so it must stay deterministic: no randomness, no frame delta.

const VEC_HULL_MIN := Vector3(-16.0, -16.0, 0.0)
const VEC_HULL_MAX := Vector3(16.0, 16.0, 72.0)
const VEC_DUCK_HULL_MAX := Vector3(16.0, 16.0, 54.0)
const VEC_VIEW := 64.0
const VEC_DUCK_VIEW := 46.0
## Origin shift when ducking or unducking in the air (feet tuck up, head stays put).
const DUCK_HULL_DELTA := VEC_HULL_MAX.z - VEC_DUCK_HULL_MAX.z

const NON_JUMP_VELOCITY := 140.0
## sv_optimizedmovement: above this upward speed you are never on the ground.
const OPTIMIZED_NON_JUMP_VELOCITY := 250.0
const MIN_WALK_NORMAL := 0.7
const STOP_EPSILON := 0.1
const MAX_CLIP_PLANES := 5
const MAX_BUMPS := 4
const COORD_RESOLUTION := 1.0 / 32.0
const GROUND_PROBE := 2.0
const DIST_EPSILON := BrushWorld.DIST_EPSILON

const DUCK_SPEED_MULTIPLIER := 0.34
const WALK_SPEED_MULTIPLIER := 0.52
const BUNNYJUMP_MAX_SPEED_FACTOR := 1.1
## CS:GO duck amount change per second.
const DUCK_RATE := 8.0
## Per-material friction is not modeled; everything behaves like default concrete.
const SURFACE_FRICTION := 1.0

var cfg: MoveConfig
var map: GameMap

# Per-move scratch state, like Source's mv/player pointers.
var _s: MoveState
var _dt := 0.0
var _buttons := 0
var _old_buttons := 0
var _fmove := 0.0
var _smove := 0.0
var _maxspeed := 0.0
var _forward := Vector3.ZERO
var _right := Vector3.ZERO


func _init(config: MoveConfig, game_map: GameMap) -> void:
	cfg = config
	map = game_map


static func hull_max(state: MoveState) -> Vector3:
	return VEC_DUCK_HULL_MAX if state.ducked else VEC_HULL_MAX


## Eye height above the origin, smoothly blended while ducking.
static func view_height(state: MoveState) -> float:
	if state.ducked:
		return VEC_DUCK_VIEW
	return lerpf(VEC_VIEW, VEC_DUCK_VIEW, state.duck_amount)


## Puts a player at a spawn or teleport destination.
static func teleport(state: MoveState, point: Dictionary) -> void:
	state.origin = point.origin + Vector3(0.0, 0.0, 1.0)
	state.velocity = Vector3.ZERO
	state.on_ground = false
	state.teleport_pitch = point.pitch
	state.teleport_yaw = point.yaw
	state.teleport_count += 1


## Simulates one tick of cmd on state.
func player_move(state: MoveState, cmd: UserCmd) -> void:
	_s = state
	_dt = 1.0 / cfg.tickrate
	_buttons = cmd.buttons
	_old_buttons = state.old_buttons
	_forward = SourceMath.forward_from_angles(cmd.pitch, cmd.yaw)
	_right = SourceMath.right_from_angles(cmd.yaw)

	if _pressed(UserCmd.IN_RELOAD):
		_restart()

	_check_parameters(cmd)
	_reduce_timers()

	if _s.velocity.z > OPTIMIZED_NON_JUMP_VELOCITY:
		_set_ground(false)
	if not _s.on_ground:
		_s.fall_velocity = -_s.velocity.z

	_duck()
	_full_walk_move()
	_touch_triggers()

	_s.old_buttons = _buttons
	_s = null


func _pressed(button: int) -> bool:
	return (_buttons & button) != 0 and (_old_buttons & button) == 0


func _restart() -> void:
	teleport(_s, map.spawns[0])
	_s.timer_state = MoveState.TimerState.NONE
	_s.timer_ticks = 0


func _check_parameters(cmd: UserCmd) -> void:
	_maxspeed = minf(cfg.player_maxspeed, cfg.sv_maxspeed)
	_fmove = cmd.forwardmove
	_smove = cmd.sidemove

	var limit := _maxspeed
	if _buttons & UserCmd.IN_SPEED:
		limit *= WALK_SPEED_MULTIPLIER
	var spd := sqrt(_fmove * _fmove + _smove * _smove)
	if spd != 0.0 and spd > limit:
		var ratio := limit / spd
		_fmove *= ratio
		_smove *= ratio


func _reduce_timers() -> void:
	if _s.stamina > 0.0:
		_s.stamina = maxf(_s.stamina - cfg.sv_staminarecoveryrate * _dt, 0.0)


## CS:GO speed/jump scale while recovering stamina: 1.0 when fully rested.
func _stamina_ratio() -> float:
	if _s.stamina <= 0.0 or cfg.sv_staminamax <= 0.0:
		return 1.0
	return clampf((cfg.sv_staminamax - _s.stamina) / cfg.sv_staminamax, 0.0, 1.0)


#region Ducking

func _duck() -> void:
	if _buttons & UserCmd.IN_DUCK:
		if not _s.ducked:
			if _s.on_ground:
				_s.duck_amount = minf(_s.duck_amount + DUCK_RATE * _dt, 1.0)
				if _s.duck_amount >= 1.0:
					_s.ducked = true
			else:
				# Ducking in the air is instant and pulls the feet up.
				_s.ducked = true
				_s.duck_amount = 1.0
				_s.origin.z += DUCK_HULL_DELTA
				_categorize_position()
	else:
		if _s.ducked:
			if _can_unduck():
				var in_air := not _s.on_ground
				_s.ducked = false
				if in_air:
					_s.origin.z -= DUCK_HULL_DELTA
				_categorize_position()
		if not _s.ducked and _s.duck_amount > 0.0:
			_s.duck_amount = maxf(_s.duck_amount - DUCK_RATE * _dt, 0.0)

	# HandleDuckingSpeedCrop: only slows you while standing on something.
	if _s.ducked and _s.on_ground:
		_fmove *= DUCK_SPEED_MULTIPLIER
		_smove *= DUCK_SPEED_MULTIPLIER


func _can_unduck() -> bool:
	var new_origin := _s.origin
	if not _s.on_ground:
		new_origin.z -= DUCK_HULL_DELTA
	var tr := map.world.trace(_s.origin, new_origin, VEC_HULL_MIN, VEC_HULL_MAX)
	return not tr.startsolid and tr.fraction == 1.0

#endregion


#region Walking

func _full_walk_move() -> void:
	_start_gravity()

	if _buttons & UserCmd.IN_JUMP:
		_check_jump_button()
	else:
		_old_buttons &= ~UserCmd.IN_JUMP

	if _s.on_ground:
		_s.velocity.z = 0.0
		_friction()

	_check_velocity()

	if _s.on_ground:
		_walk_move()
	else:
		_air_move()

	_categorize_position()
	_check_velocity()
	_finish_gravity()

	if _s.on_ground:
		_s.velocity.z = 0.0


func _start_gravity() -> void:
	_s.velocity.z -= cfg.sv_gravity * 0.5 * _dt
	_check_velocity()


func _finish_gravity() -> void:
	_s.velocity.z -= cfg.sv_gravity * 0.5 * _dt
	_check_velocity()


func _check_velocity() -> void:
	for i in 3:
		var v := _s.velocity[i]
		if is_nan(v):
			v = 0.0
		_s.velocity[i] = clampf(v, -cfg.sv_maxvelocity, cfg.sv_maxvelocity)


func _check_jump_button() -> void:
	if not _s.on_ground:
		# Holding jump in the air means you must release before the next jump.
		_old_buttons |= UserCmd.IN_JUMP
		return
	if not cfg.sv_autobunnyhopping and (_old_buttons & UserCmd.IN_JUMP):
		return

	if not cfg.sv_enablebunnyhopping:
		_prevent_bunny_jumping()

	_set_ground(false)

	var impulse := cfg.sv_jump_impulse * _stamina_ratio()
	if _s.ducked:
		_s.velocity.z = impulse
	else:
		_s.velocity.z += impulse

	if cfg.sv_staminajumpcost > 0.0:
		_s.stamina = minf(_s.stamina + cfg.sv_staminajumpcost * cfg.sv_jump_impulse, cfg.sv_staminamax)

	_finish_gravity()
	_old_buttons |= UserCmd.IN_JUMP


func _prevent_bunny_jumping() -> void:
	var max_scaled := BUNNYJUMP_MAX_SPEED_FACTOR * _maxspeed
	if max_scaled <= 0.0:
		return
	var spd := _s.velocity.length()
	if spd <= max_scaled:
		return
	_s.velocity *= max_scaled / spd


func _friction() -> void:
	var speed := _s.velocity.length()
	if speed < 0.1:
		return
	var drop := 0.0
	if _s.on_ground:
		var friction := cfg.sv_friction * SURFACE_FRICTION
		var control := maxf(speed, cfg.sv_stopspeed)
		drop += control * friction * _dt
	var newspeed := maxf(speed - drop, 0.0)
	if newspeed != speed:
		_s.velocity *= newspeed / speed


## Flattened forward/right scaled by the move inputs, like Source's wishvel.
func _wish_velocity() -> Vector3:
	var fwd := Vector3(_forward.x, _forward.y, 0.0).normalized()
	var rt := Vector3(_right.x, _right.y, 0.0).normalized()
	var wishvel := fwd * _fmove + rt * _smove
	wishvel.z = 0.0
	return wishvel


func _walk_move() -> void:
	var wishvel := _wish_velocity()
	var wishdir := wishvel.normalized()
	var wishspeed := minf(wishvel.length(), _maxspeed)

	_s.velocity.z = 0.0
	_accelerate(wishdir, wishspeed, cfg.sv_accelerate)
	_s.velocity.z = 0.0

	var ratio := _stamina_ratio()
	if ratio < 1.0:
		_s.velocity.x *= ratio
		_s.velocity.y *= ratio

	var spd := _s.velocity.length()
	if spd > _maxspeed:
		_s.velocity *= _maxspeed / spd
		spd = _maxspeed

	if spd < 1.0:
		_s.velocity = Vector3.ZERO
		return

	var dest := _s.origin + _s.velocity * _dt
	dest.z = _s.origin.z
	var tr := _trace(_s.origin, dest)
	if tr.fraction == 1.0:
		_s.origin = tr.endpos
		_stay_on_ground()
		return

	_step_move()
	_stay_on_ground()


func _accelerate(wishdir: Vector3, wishspeed: float, accel: float) -> void:
	var currentspeed := _s.velocity.dot(wishdir)
	var addspeed := wishspeed - currentspeed
	if addspeed <= 0.0:
		return
	var accelspeed := minf(accel * _dt * wishspeed * SURFACE_FRICTION, addspeed)
	_s.velocity += wishdir * accelspeed


func _step_move() -> void:
	var start_origin := _s.origin
	var start_velocity := _s.velocity

	# Plain slide move.
	_try_player_move()
	var down_origin := _s.origin
	var down_velocity := _s.velocity

	# Step up, slide, step back down.
	_s.origin = start_origin
	_s.velocity = start_velocity
	var up := _s.origin + Vector3(0.0, 0.0, cfg.sv_stepsize + DIST_EPSILON)
	var tr := _trace(_s.origin, up)
	if not tr.startsolid and not tr.allsolid:
		_s.origin = tr.endpos
	_try_player_move()

	var down := _s.origin - Vector3(0.0, 0.0, cfg.sv_stepsize + DIST_EPSILON)
	tr = _trace(_s.origin, down)
	if not tr.startsolid and not tr.allsolid:
		_s.origin = tr.endpos

	# Stepped onto something we can't stand on: use the plain slide move.
	if tr.normal.z < MIN_WALK_NORMAL:
		_s.origin = down_origin
		_s.velocity = down_velocity
		return

	var up_origin := _s.origin
	var down_dist := Vector2(down_origin.x - start_origin.x, down_origin.y - start_origin.y).length_squared()
	var up_dist := Vector2(up_origin.x - start_origin.x, up_origin.y - start_origin.y).length_squared()
	if down_dist > up_dist:
		_s.origin = down_origin
		_s.velocity = down_velocity
	else:
		_s.velocity.z = down_velocity.z


func _stay_on_ground() -> void:
	var start := _s.origin + Vector3(0.0, 0.0, GROUND_PROBE)
	var end := _s.origin - Vector3(0.0, 0.0, cfg.sv_stepsize)
	var tr := _trace(_s.origin, start)
	start = tr.endpos
	tr = _trace(start, end)
	if tr.fraction > 0.0 and tr.fraction < 1.0 and not tr.startsolid and tr.normal.z >= MIN_WALK_NORMAL:
		if absf(_s.origin.z - tr.endpos.z) > 0.5 * COORD_RESOLUTION:
			_s.origin = tr.endpos

#endregion


#region Air

func _air_move() -> void:
	var wishvel := _wish_velocity()
	var wishdir := wishvel.normalized()
	var wishspeed := minf(wishvel.length(), _maxspeed)
	_air_accelerate(wishdir, wishspeed, cfg.sv_airaccelerate)
	_try_player_move()


## The heart of strafing and surfing: the speed cap (30) applies to the
## projection on wishdir, but the acceleration uses the full wishspeed.
func _air_accelerate(wishdir: Vector3, wishspeed: float, accel: float) -> void:
	var wishspd := minf(wishspeed, cfg.sv_air_max_wishspeed)
	var currentspeed := _s.velocity.dot(wishdir)
	var addspeed := wishspd - currentspeed
	if addspeed <= 0.0:
		return
	var accelspeed := minf(accel * wishspeed * _dt * SURFACE_FRICTION, addspeed)
	_s.velocity += wishdir * accelspeed

#endregion


#region Collision response

func _try_player_move() -> void:
	var planes: Array[Vector3] = []
	var original_velocity := _s.velocity
	var primal_velocity := _s.velocity
	var all_fraction := 0.0
	var time_left := _dt

	for bump in MAX_BUMPS:
		if _s.velocity == Vector3.ZERO:
			break

		var end := _s.origin + _s.velocity * time_left
		var tr := _trace(_s.origin, end)
		all_fraction += tr.fraction

		if tr.allsolid:
			_s.velocity = Vector3.ZERO
			return

		if tr.fraction > 0.0:
			_s.origin = tr.endpos
			original_velocity = _s.velocity
			planes.clear()

		if tr.fraction == 1.0:
			break

		time_left -= time_left * tr.fraction

		# Rampbug fix: hitting a plane we already clipped against this move is a
		# rounding artifact on sloped brushes, not a crease. Source would treat
		# the duplicate as a second plane, find no crease direction and zero the
		# velocity (a dead stop mid-surf). Like Quake 3 and the surf fix plugins,
		# nudge out along the plane and keep going instead.
		var duplicate := false
		for plane in planes:
			if plane.dot(tr.normal) > 0.99:
				duplicate = true
				break
		if duplicate:
			_s.velocity += tr.normal
			continue

		if planes.size() >= MAX_CLIP_PLANES:
			_s.velocity = Vector3.ZERO
			break

		planes.append(tr.normal)

		if planes.size() == 1 and not _s.on_ground:
			# Single plane while airborne: this is the surf ramp case.
			var overbounce := 1.0
			if planes[0].z <= MIN_WALK_NORMAL:
				overbounce = 1.0 + cfg.sv_bounce * (1.0 - SURFACE_FRICTION)
			_s.velocity = _clip_velocity(original_velocity, planes[0], overbounce)
			original_velocity = _s.velocity
		else:
			var i := 0
			while i < planes.size():
				_s.velocity = _clip_velocity(original_velocity, planes[i], 1.0)
				var j := 0
				while j < planes.size():
					if j != i and _s.velocity.dot(planes[j]) < 0.0:
						break
					j += 1
				if j == planes.size():
					break
				i += 1

			if i == planes.size():
				# Stuck in a crease: slide along it, or stop if there are more than two planes.
				if planes.size() != 2:
					_s.velocity = Vector3.ZERO
					break
				var dir := planes[0].cross(planes[1]).normalized()
				_s.velocity = dir * dir.dot(_s.velocity)

			if _s.velocity.dot(primal_velocity) <= 0.0:
				_s.velocity = Vector3.ZERO
				break

	if all_fraction == 0.0:
		_s.velocity = Vector3.ZERO


static func _clip_velocity(input: Vector3, normal: Vector3, overbounce: float) -> Vector3:
	var backoff := input.dot(normal) * overbounce
	var out := input - normal * backoff
	for i in 3:
		if out[i] > -STOP_EPSILON and out[i] < STOP_EPSILON:
			out[i] = 0.0
	# Make sure we aren't still moving through the plane.
	var adjust := out.dot(normal)
	if adjust < 0.0:
		out -= normal * adjust
	return out

#endregion


#region Ground

func _categorize_position() -> void:
	if _s.velocity.z > NON_JUMP_VELOCITY:
		_set_ground(false)
		return
	var point := _s.origin - Vector3(0.0, 0.0, GROUND_PROBE)
	var tr := _trace(_s.origin, point)
	if not tr.hit or tr.normal.z < MIN_WALK_NORMAL:
		tr = _try_touch_ground_in_quadrants(_s.origin, point)
	_set_ground(tr.hit and tr.normal.z >= MIN_WALK_NORMAL)


## Lets you stand on edges where the full-hull trace hits a steep bevel.
func _try_touch_ground_in_quadrants(start: Vector3, end: Vector3) -> BrushWorld.Trace:
	var mins := VEC_HULL_MIN
	var maxs := hull_max(_s)
	var quadrants := [
		[mins, Vector3(minf(0.0, maxs.x), minf(0.0, maxs.y), maxs.z)],
		[Vector3(maxf(0.0, mins.x), maxf(0.0, mins.y), mins.z), maxs],
		[Vector3(mins.x, maxf(0.0, mins.y), mins.z), Vector3(minf(0.0, maxs.x), maxs.y, maxs.z)],
		[Vector3(maxf(0.0, mins.x), mins.y, mins.z), Vector3(maxs.x, minf(0.0, maxs.y), maxs.z)],
	]
	var tr: BrushWorld.Trace
	for q in quadrants:
		tr = map.world.trace(start, end, q[0], q[1])
		if tr.hit and tr.normal.z >= MIN_WALK_NORMAL:
			return tr
	return tr


func _set_ground(on_ground: bool) -> void:
	if on_ground and not _s.on_ground:
		if cfg.sv_staminalandcost > 0.0 and _s.fall_velocity > 0.0:
			_s.stamina = minf(_s.stamina + cfg.sv_staminalandcost * _s.fall_velocity, cfg.sv_staminamax)
		_s.fall_velocity = 0.0
	_s.on_ground = on_ground
	if on_ground:
		_s.velocity.z = 0.0

#endregion


#region Triggers

func _touch_triggers() -> void:
	var in_start := false
	for brush in map.triggers.touching(_s.origin, VEC_HULL_MIN, hull_max(_s)):
		match str(brush.props.get("classname", "")):
			"trigger_teleport":
				var dest: Variant = map.destinations.get(str(brush.props.get("target", "")))
				if dest != null:
					teleport(_s, dest)
					_s.timer_state = MoveState.TimerState.NONE
					return
			"trigger_timer_start":
				in_start = true
			"trigger_timer_end":
				if _s.timer_state == MoveState.TimerState.RUNNING:
					_s.timer_state = MoveState.TimerState.FINISHED

	if in_start:
		_s.timer_state = MoveState.TimerState.IN_START
		_s.timer_ticks = 0
	elif _s.timer_state == MoveState.TimerState.IN_START:
		_s.timer_state = MoveState.TimerState.RUNNING
	if _s.timer_state == MoveState.TimerState.RUNNING:
		_s.timer_ticks += 1

#endregion


func _trace(start: Vector3, end: Vector3) -> BrushWorld.Trace:
	return map.world.trace(start, end, VEC_HULL_MIN, hull_max(_s))

