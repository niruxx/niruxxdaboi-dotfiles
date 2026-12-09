class_name InputSampler
extends Node
## Turns keyboard/mouse state into one UserCmd per tick, like Source's CreateMove.

const FORWARD_SPEED := 450.0
const SIDE_SPEED := 450.0

var pitch := 0.0
var yaw := 0.0
var _jump_pulse := false
var _restart_pulse := false


## Restart the run on the next tick (used by the pause menu).
func request_restart() -> void:
	_restart_pulse = true


func set_angles(new_pitch: float, new_yaw: float) -> void:
	pitch = new_pitch
	yaw = new_yaw


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		# screen_relative is unaffected by window scaling, so sensitivity matches CS.
		var motion: Vector2 = event.screen_relative
		yaw = fposmod(yaw - motion.x * Settings.sensitivity * Settings.M_YAW, 360.0)
		var dy := -motion.y if Settings.invert_y else motion.y
		pitch = clampf(pitch + dy * Settings.sensitivity * Settings.M_PITCH, -89.0, 89.0)
	elif event is InputEventMouseButton and event.pressed and Settings.scroll_jump:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN or event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_jump_pulse = true


func build_cmd(seq: int) -> UserCmd:
	var cmd := UserCmd.new()
	cmd.seq = seq
	cmd.pitch = pitch
	cmd.yaw = yaw
	if _restart_pulse:
		cmd.buttons |= UserCmd.IN_RELOAD
		_restart_pulse = false
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_jump_pulse = false
		return cmd

	# Opposing keys cancel out, same as Source's key states.
	cmd.forwardmove = (Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")) * FORWARD_SPEED
	cmd.sidemove = (Input.get_action_strength("move_right") - Input.get_action_strength("move_left")) * SIDE_SPEED
	if Input.is_action_pressed("jump") or _jump_pulse:
		cmd.buttons |= UserCmd.IN_JUMP
	if Input.is_action_pressed("duck"):
		cmd.buttons |= UserCmd.IN_DUCK
	if Input.is_action_pressed("walk"):
		cmd.buttons |= UserCmd.IN_SPEED
	if Input.is_action_pressed("restart"):
		cmd.buttons |= UserCmd.IN_RELOAD
	_jump_pulse = false
	return cmd
