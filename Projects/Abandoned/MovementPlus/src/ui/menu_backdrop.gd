class_name MenuBackdrop
extends Node3D
## Slow camera flyover of a map behind the main menu.

const MAP := "res://maps/surf_aurora.map"
const SPEED := 420.0
const HEIGHT := 420.0
const LOOP_SECONDS := 14.0
const FADE_SECONDS := 0.8

var _camera: Camera3D
var _fade: ColorRect
var _start := Vector3.ZERO
var _yaw := 0.0
var _time := 0.0


func _ready() -> void:
	var map := GameMap.load_from_file(MAP)
	if map == null:
		return
	GameMap.build_visuals(MAP, self)
	add_child(MapEnvironment.build(map.info.get("sky", "day"), Settings.shadows))
	_start = map.spawns[0].origin
	_yaw = map.spawns[0].yaw

	_camera = Camera3D.new()
	_camera.fov = 70.0
	_camera.far = 1500.0
	add_child(_camera)
	_camera.make_current()

	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)


func _process(delta: float) -> void:
	if _camera == null:
		return
	_time = fmod(_time + delta, LOOP_SECONDS)
	var forward := SourceMath.forward_from_angles(0.0, _yaw)
	var right := SourceMath.right_from_angles(_yaw)
	# Glide along the first ramp from just outside the spawn room, swaying gently.
	var travel := _time * SPEED
	var sway := sin(_time * 0.45) * 160.0
	var pos := _start + forward * (travel + 900.0) + right * (sway + 420.0) + Vector3(0, 0, HEIGHT - travel * 0.1)
	_camera.global_position = SourceMath.to_godot(pos)
	_camera.global_basis = SourceMath.view_basis(24.0 + sin(_time * 0.3) * 4.0, _yaw + 18.0 + sin(_time * 0.35) * 8.0)

	var edge := minf(_time, LOOP_SECONDS - _time)
	_fade.color.a = clampf(1.0 - edge / FADE_SECONDS, 0.0, 1.0)
