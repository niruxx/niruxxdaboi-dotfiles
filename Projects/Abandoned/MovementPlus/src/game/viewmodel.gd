class_name ViewModel
extends Node
## First-person hands and knife, drawn like a CS viewmodel.
##
## The model lives in its own SubViewport world with its own camera and FOV,
## composited over the game view, so it never clips into walls and keeps the
## same size whatever the player's FOV is. It is built from primitive meshes so
## the project needs no art assets; swap _build_model() for real meshes later.
##
## Motion: mouse sway, run bob, strafe tilt (nice on surf ramps), vertical
## speed drift, landing dip, a draw animation and a CS-style inspect.

## Rig rest pose relative to the viewmodel camera (meters, degrees).
const REST_POSITION := Vector3(0.15, -0.14, -0.4)
const REST_ROTATION := Vector3(12.0, 20.0, 6.0)

## Inspect keyframes: [time, arm position offset, arm rotation offset, wrist
## rotation] (degrees). Like CS, the arm lifts a little and the wrist turns the
## blade to show one side, then flips it to show the other.
const INSPECT := [
	[0.0, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO],
	[0.4, Vector3(-0.05, 0.05, -0.02), Vector3(8.0, 22.0, 0.0), Vector3(0.0, 0.0, -75.0)],
	[1.2, Vector3(-0.055, 0.06, -0.02), Vector3(10.0, 26.0, 0.0), Vector3(-6.0, 0.0, -85.0)],
	[1.6, Vector3(-0.05, 0.055, -0.02), Vector3(8.0, 18.0, 0.0), Vector3(0.0, 0.0, 80.0)],
	[2.35, Vector3(-0.045, 0.06, -0.02), Vector3(10.0, 14.0, 0.0), Vector3(6.0, 0.0, 92.0)],
	[2.8, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO],
]
const DRAW_TIME := 0.45

var player: Player

var _viewport: SubViewport
var _layer: CanvasLayer
var _camera: Camera3D
var _rig: Node3D
## Parent of the rig; mirrored (scale.x = -1) for left-handed mode.
var _side: Node3D
var _wrist: Node3D
var _inspect_time := -1.0
var _draw_time := 0.0
var _bob_phase := 0.0
var _sway := Vector2.ZERO
var _last_angles := Vector2.ZERO
var _tilt := 0.0
var _vertical := 0.0
var _land := 0.0
var _land_velocity := 0.0
var _was_on_ground := true


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 0
	add_child(_layer)
	var view := SubViewportContainer.new()
	view.stretch = true
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(view)

	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	# Purely visual: never let it see or consume mouse/keyboard input.
	_viewport.gui_disable_input = true
	_viewport.handle_input_locally = false
	view.add_child(_viewport)

	var env := Environment.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.45, 0.55, 0.7)
	sky_material.sky_horizon_color = Color(0.75, 0.72, 0.68)
	sky_material.ground_bottom_color = Color(0.2, 0.18, 0.16)
	var sky := Sky.new()
	sky.sky_material = sky_material
	env.sky = sky
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_viewport.add_child(world_env)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40.0, -35.0, 0.0)
	key.light_energy = 1.3
	_viewport.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-10.0, 150.0, 0.0)
	rim.light_energy = 0.5
	rim.light_color = Color(0.7, 0.8, 1.0)
	_viewport.add_child(rim)

	_camera = Camera3D.new()
	_camera.near = 0.01
	_camera.far = 10.0
	_viewport.add_child(_camera)
	_camera.make_current()

	_side = Node3D.new()
	_viewport.add_child(_side)
	_rig = Node3D.new()
	_side.add_child(_rig)
	_build_model(_rig)

	_apply_settings()
	Settings.changed.connect(_apply_settings)
	_draw_time = DRAW_TIME


func _apply_settings() -> void:
	_layer.visible = Settings.show_viewmodel
	_camera.fov = Settings.vertical_fov_for(Settings.viewmodel_fov)
	_side.scale.x = -1.0 if Settings.viewmodel_left else 1.0


func inspect() -> void:
	if _inspect_time < 0.0 and _draw_time <= 0.0:
		_inspect_time = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inspect") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		inspect()


func _process(delta: float) -> void:
	if player == null or not Settings.show_viewmodel:
		return
	var s := player.state
	var angles := Vector2(player.sampler.yaw, player.sampler.pitch)
	var hvel := Vector2(s.velocity.x, s.velocity.y)
	var speed := hvel.length()

	# Mouse sway: the model lags behind fast look movement, then settles.
	var look := Vector2(wrapf(angles.x - _last_angles.x, -180.0, 180.0), angles.y - _last_angles.y)
	_last_angles = angles
	_sway = (_sway + look * 0.012).clampf(-0.06, 0.06)
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-delta * 9.0))

	# Run bob, only on the ground.
	var bob := Vector3.ZERO
	if s.on_ground and speed > 20.0:
		var amount := clampf(speed / 250.0, 0.0, 1.2)
		_bob_phase += delta * (6.0 + amount * 5.0)
		bob = Vector3(sin(_bob_phase) * 0.008, -absf(cos(_bob_phase)) * 0.01, 0.0) * amount

	# Strafe tilt: roll toward sideways velocity relative to where you look.
	var right := SourceMath.right_from_angles(player.sampler.yaw)
	var lateral := hvel.dot(Vector2(right.x, right.y))
	_tilt = lerpf(_tilt, clampf(lateral / 400.0, -1.0, 1.0) * -7.0, 1.0 - exp(-delta * 6.0))
	_vertical = lerpf(_vertical, clampf(s.velocity.z / 900.0, -1.0, 1.0), 1.0 - exp(-delta * 5.0))

	# Landing dip: a damped spring kicked by the fall speed.
	if s.on_ground and not _was_on_ground:
		_land_velocity -= clampf(s.fall_velocity / 600.0, 0.15, 1.0) * 0.6
	_was_on_ground = s.on_ground
	_land_velocity += (-_land * 120.0 - _land_velocity * 14.0) * delta
	_land += _land_velocity * delta

	var pos := REST_POSITION + bob + Vector3(-_sway.x, _sway.y * 0.6, 0.0) * 0.5
	pos.y += _land * 0.05 - _vertical * 0.02
	var rot := REST_ROTATION + Vector3(-_sway.y * 60.0 - _vertical * 4.0, _sway.x * 70.0, _tilt)

	if _draw_time > 0.0:
		_draw_time = maxf(_draw_time - delta, 0.0)
		var t := smoothstep(0.0, 1.0, 1.0 - _draw_time / DRAW_TIME)
		pos += Vector3(0.0, -0.25, 0.1) * (1.0 - t)
		rot += Vector3(-45.0, 10.0, 0.0) * (1.0 - t)
	elif _inspect_time >= 0.0:
		_inspect_time += delta
		var pose := _inspect_pose(_inspect_time)
		pos += pose[0]
		rot += pose[1]
		_wrist.rotation_degrees = pose[2]
		if _inspect_time >= INSPECT[-1][0]:
			_inspect_time = -1.0
			_wrist.rotation_degrees = Vector3.ZERO

	_rig.position = pos
	_rig.rotation_degrees = rot


## Smoothly interpolated inspect pose at time t: [arm position, arm rotation, wrist rotation].
func _inspect_pose(t: float) -> Array:
	for i in range(1, INSPECT.size()):
		var b: Array = INSPECT[i]
		if t <= b[0]:
			var a: Array = INSPECT[i - 1]
			var f := smoothstep(0.0, 1.0, (t - a[0]) / (b[0] - a[0]))
			return [a[1].lerp(b[1], f), a[2].lerp(b[2], f), a[3].lerp(b[3], f)]
	return [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]


#region Model

func _material(color: Color, metallic := 0.0, roughness := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m


func _part(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Gloved hand holding a knife. Origin is the middle of the grip; the blade
## points along -Z (away from the camera), the edge faces down. The hand and
## knife hang off a wrist joint so inspect can turn them without the arm.
func _build_model(root: Node3D) -> void:
	var sleeve := _material(Color(0.13, 0.17, 0.22), 0.0, 0.9)
	var cuff := _material(Color(0.08, 0.09, 0.1), 0.0, 0.7)
	var glove := _material(Color(0.1, 0.1, 0.11), 0.0, 0.6)
	var knuckle := _material(Color(0.16, 0.16, 0.17), 0.0, 0.5)
	var steel := _material(Color(0.8, 0.82, 0.85), 1.0, 0.2)
	var rubber := _material(Color(0.12, 0.12, 0.12), 0.0, 0.85)
	var accent := _material(UiTheme.ACCENT.darkened(0.25), 0.3, 0.4)

	# Forearm and sleeve, running back toward the bottom right of the screen.
	var arm := CylinderMesh.new()
	arm.top_radius = 0.032
	arm.bottom_radius = 0.04
	arm.height = 0.42
	_part(root, arm, sleeve, Vector3(0.03, -0.04, 0.27), Vector3(76.0, 0.0, 0.0))
	var cuff_mesh := CylinderMesh.new()
	cuff_mesh.top_radius = 0.035
	cuff_mesh.bottom_radius = 0.035
	cuff_mesh.height = 0.035
	_part(root, cuff_mesh, cuff, Vector3(0.024, -0.022, 0.075), Vector3(76.0, 0.0, 0.0))

	_wrist = Node3D.new()
	root.add_child(_wrist)

	# Rounded palm wrapped around the grip (an ellipsoid, not a box).
	var palm := _part(_wrist, _sphere(0.5), glove, Vector3(0.019, -0.004, 0.022))
	palm.scale = Vector3(0.042, 0.052, 0.088)
	var heel := _part(_wrist, _sphere(0.5), glove, Vector3(0.012, -0.012, 0.055))
	heel.scale = Vector3(0.04, 0.04, 0.045)
	# Wrist tapering into the cuff.
	var wrist := CylinderMesh.new()
	wrist.top_radius = 0.022
	wrist.bottom_radius = 0.027
	wrist.height = 0.045
	_part(_wrist, wrist, glove, Vector3(0.016, -0.012, 0.075), Vector3(80.0, 0.0, 0.0))

	# Four fingers curled over the top of the handle and down its far side:
	# knuckle, first segment, second segment, fingertip.
	var segment_a := _capsule(0.0092, 0.034)
	var segment_b := _capsule(0.0086, 0.028)
	for i in 4:
		var z := -0.024 + i * 0.0175
		var shrink := 1.0 - absf(i - 1.2) * 0.06
		_part(_wrist, _sphere(0.0105 * shrink), knuckle, Vector3(0.021, 0.017, z))
		_part(_wrist, segment_a, glove, Vector3(0.006, 0.022, z), Vector3(0.0, 0.0, 78.0))
		_part(_wrist, segment_b, glove, Vector3(-0.014, 0.008, z), Vector3(0.0, 0.0, 18.0))
		_part(_wrist, _sphere(0.0084), glove, Vector3(-0.017, -0.006, z))
	# Thumb along the near side of the grip, tip pointing toward the blade.
	_part(_wrist, _capsule(0.0105, 0.042), glove, Vector3(-0.006, -0.016, -0.004), Vector3(-70.0, 0.0, -25.0))
	_part(_wrist, _sphere(0.0095), glove, Vector3(-0.011, -0.013, -0.026))

	# Knife: handle, pommel, guard and a clip-point blade.
	var handle := CylinderMesh.new()
	handle.top_radius = 0.012
	handle.bottom_radius = 0.014
	handle.height = 0.11
	_part(_wrist, handle, rubber, Vector3(0.0, 0.0, 0.01), Vector3(90.0, 0.0, 0.0))
	var pommel := CylinderMesh.new()
	pommel.top_radius = 0.015
	pommel.bottom_radius = 0.015
	pommel.height = 0.012
	_part(_wrist, pommel, accent, Vector3(0.0, 0.0, 0.07), Vector3(90.0, 0.0, 0.0))
	var guard := BoxMesh.new()
	guard.size = Vector3(0.012, 0.048, 0.01)
	_part(_wrist, guard, steel, Vector3(0.0, -0.002, -0.05))
	_part(_wrist, _blade_mesh(), steel, Vector3(0.0, 0.0, -0.055))


## A flat knife blade: straight spine, a clip point and a curved belly, extruded
## to a few millimetres. Profile is in the YZ plane, pointing toward -Z.
func _blade_mesh() -> ArrayMesh:
	var profile := PackedVector2Array([  # (z, y)
		Vector2(0.0, 0.015), Vector2(-0.15, 0.015), Vector2(-0.19, 0.008), Vector2(-0.215, -0.004),
		Vector2(-0.2, -0.012), Vector2(-0.16, -0.019), Vector2(-0.08, -0.021), Vector2(0.0, -0.019),
	])
	var half := 0.0022
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := profile.size()
	for side in [-1.0, 1.0]:
		for i in range(1, n - 1):
			var tri := [profile[0], profile[i], profile[i + 1]]
			if side < 0.0:
				tri.reverse()
			for p in tri:
				st.add_vertex(Vector3(side * half, p.y, p.x))
	for i in n:
		var a := profile[i]
		var b := profile[(i + 1) % n]
		var a0 := Vector3(-half, a.y, a.x)
		var a1 := Vector3(half, a.y, a.x)
		var b0 := Vector3(-half, b.y, b.x)
		var b1 := Vector3(half, b.y, b.x)
		for p in [a0, b0, b1, a0, b1, a1]:
			st.add_vertex(p)
	st.generate_normals()
	return st.commit()


func _sphere(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 24
	m.rings = 12
	return m


func _capsule(radius: float, height: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = 20
	m.rings = 6
	return m

#endregion
