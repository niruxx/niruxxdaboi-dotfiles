class_name Player
extends Node3D
## One connected player: simulation state, network bookkeeping and rendering.

## Corrections larger than this (in units) snap instead of being smoothed.
const MAX_SMOOTHED_CORRECTION := 64.0
const CORRECTION_DECAY := 15.0
const SNAPSHOT_BUFFER := 64

var peer_id := 0
var display_name := ""
var is_local := false
var state := MoveState.new()
## Clients wait for the first server snapshot before predicting.
var has_state := false

# Server side.
var cmd_queue: Array[UserCmd] = []
var cmd_budget := 0
var last_processed_seq := 0
var last_received_seq := 0
var last_pitch := 0.0
var last_yaw := 0.0

# Local prediction.
var next_seq := 1
var pending: Array[UserCmd] = []
var predicted := {}

var camera: Camera3D
var sampler: InputSampler

var _prev_origin := Vector3.ZERO
var _cur_origin := Vector3.ZERO
var _correction := Vector3.ZERO
var _seen_teleports := 0
## Remote players on clients: [tick, origin, pitch, yaw, duck_amount]
var _snapshots: Array = []
var _interpolate_snapshots := false
var _body: MeshInstance3D


func setup(id: int, player_name: String, local: bool, from_snapshots: bool) -> void:
	peer_id = id
	display_name = player_name
	is_local = local
	_interpolate_snapshots = from_snapshots
	name = str(id)
	if local:
		sampler = InputSampler.new()
		add_child(sampler)
		camera = Camera3D.new()
		camera.fov = Settings.vertical_fov()
		Settings.changed.connect(_on_settings_changed)
		camera.near = 2.0 * SourceMath.UNIT_TO_METERS
		camera.far = 32768.0 * SourceMath.UNIT_TO_METERS
		add_child(camera)
		camera.top_level = true
		camera.make_current()
		var viewmodel := ViewModel.new()
		viewmodel.player = self
		add_child(viewmodel)
	else:
		_build_body()


func _on_settings_changed() -> void:
	camera.fov = Settings.vertical_fov()


func _build_body() -> void:
	var size := (GameMovement.VEC_HULL_MAX - GameMovement.VEC_HULL_MIN) * SourceMath.UNIT_TO_METERS
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size.x, size.z, size.y)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.from_hsv(fposmod(peer_id * 0.618, 1.0), 0.6, 0.9)
	mesh.material = material
	_body = MeshInstance3D.new()
	_body.mesh = mesh
	_body.position.y = size.z * 0.5
	add_child(_body)

	var label := Label3D.new()
	label.text = display_name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	label.pixel_size = 0.0015
	label.position.y = size.z + 0.25
	add_child(label)


## Call after every simulated tick so rendering can interpolate between ticks.
func after_tick() -> void:
	_prev_origin = _cur_origin
	_cur_origin = state.origin


func reset_render() -> void:
	_prev_origin = state.origin
	_cur_origin = state.origin
	_correction = Vector3.ZERO


## Smooths out a prediction correction instead of snapping the camera.
func corrected_from(old_origin: Vector3) -> void:
	var delta := old_origin - state.origin
	_correction = _correction + delta if delta.length() < MAX_SMOOTHED_CORRECTION else Vector3.ZERO
	_cur_origin = state.origin
	_prev_origin = state.origin


func push_snapshot(tick: int, snapshot_state: MoveState, pitch: float, yaw: float) -> void:
	state = snapshot_state
	_snapshots.append([tick, snapshot_state.origin, pitch, yaw, snapshot_state.duck_amount])
	if _snapshots.size() > SNAPSHOT_BUFFER:
		_snapshots.pop_front()


func _process(delta: float) -> void:
	if is_local and state.teleport_count != _seen_teleports:
		_seen_teleports = state.teleport_count
		sampler.set_angles(state.teleport_pitch, state.teleport_yaw)
		reset_render()

	if _interpolate_snapshots:
		return

	var origin := _prev_origin.lerp(_cur_origin, Engine.get_physics_interpolation_fraction()) + _correction
	_correction = _correction.lerp(Vector3.ZERO, 1.0 - exp(-delta * CORRECTION_DECAY))

	if is_local:
		var eye := origin + Vector3(0.0, 0.0, GameMovement.view_height(state))
		camera.global_position = SourceMath.to_godot(eye)
		camera.global_basis = SourceMath.view_basis(sampler.pitch, sampler.yaw)
		position = SourceMath.to_godot(origin)
	else:
		_place_body(origin, last_yaw, state.duck_amount)


## Renders a remote player at a (fractional) server tick from the snapshot buffer.
func render_at(tick: float) -> void:
	if _snapshots.is_empty():
		return
	var newest: Array = _snapshots[-1]
	if tick >= newest[0]:
		_place_body(newest[1], newest[3], newest[4])
		return
	for i in range(_snapshots.size() - 1, 0, -1):
		var a: Array = _snapshots[i - 1]
		var b: Array = _snapshots[i]
		if tick >= a[0]:
			var t: float = (tick - a[0]) / float(b[0] - a[0])
			var yaw := rad_to_deg(lerp_angle(deg_to_rad(a[3]), deg_to_rad(b[3]), t))
			var origin: Vector3 = a[1].lerp(b[1], t)
			_place_body(origin, yaw, lerpf(a[4], b[4], t))
			return
	_place_body(_snapshots[0][1], _snapshots[0][3], _snapshots[0][4])


func _place_body(origin: Vector3, yaw: float, duck_amount: float) -> void:
	position = SourceMath.to_godot(origin)
	rotation = Vector3(0.0, deg_to_rad(yaw), 0.0)
	if _body:
		var height := lerpf(1.0, GameMovement.VEC_DUCK_HULL_MAX.z / GameMovement.VEC_HULL_MAX.z, duck_amount)
		_body.scale.y = height
		_body.position.y = (_body.mesh as BoxMesh).size.y * 0.5 * height
