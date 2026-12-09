class_name MoveState
extends RefCounted
## Everything the movement simulation reads and writes for one player.
## The server sends this to the owning client for prediction reconciliation.

enum TimerState { NONE, IN_START, RUNNING, FINISHED }

const ORIGIN_EPSILON := 0.01
const VELOCITY_EPSILON := 0.01

var origin := Vector3.ZERO
var velocity := Vector3.ZERO
var on_ground := false
var ducked := false
var duck_amount := 0.0
var stamina := 0.0
var fall_velocity := 0.0
var old_buttons := 0
var timer_state := TimerState.NONE
var timer_ticks := 0
## Bumped every time the player is teleported so the client can snap its view.
var teleport_count := 0
var teleport_pitch := 0.0
var teleport_yaw := 0.0


func copy() -> MoveState:
	var s := MoveState.new()
	s.from_array(to_array())
	return s


func to_array() -> Array:
	return [origin, velocity, on_ground, ducked, duck_amount, stamina, fall_velocity,
		old_buttons, timer_state, timer_ticks, teleport_count, teleport_pitch, teleport_yaw]


func from_array(data: Array) -> void:
	origin = data[0]
	velocity = data[1]
	on_ground = data[2]
	ducked = data[3]
	duck_amount = data[4]
	stamina = data[5]
	fall_velocity = data[6]
	old_buttons = data[7]
	timer_state = data[8]
	timer_ticks = data[9]
	teleport_count = data[10]
	teleport_pitch = data[11]
	teleport_yaw = data[12]


## True when a prediction agrees with the server closely enough to skip a replay.
func matches(other: MoveState) -> bool:
	return origin.distance_squared_to(other.origin) < ORIGIN_EPSILON * ORIGIN_EPSILON \
		and velocity.distance_squared_to(other.velocity) < VELOCITY_EPSILON * VELOCITY_EPSILON \
		and on_ground == other.on_ground \
		and ducked == other.ducked \
		and absf(duck_amount - other.duck_amount) < 0.001 \
		and absf(stamina - other.stamina) < 0.01 \
		and old_buttons == other.old_buttons \
		and timer_state == other.timer_state \
		and teleport_count == other.teleport_count
