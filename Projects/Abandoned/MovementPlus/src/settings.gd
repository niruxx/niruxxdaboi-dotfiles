extends Node
## Per-machine client settings, saved to user://settings.cfg.
## (Windows: %APPDATA%/Godot/app_userdata/MovementPlus, Linux: ~/.local/share/godot/app_userdata/MovementPlus)

signal changed

const PATH := "user://settings.cfg"

## Source's m_yaw / m_pitch: degrees per mouse count at sensitivity 1,
## so CS sensitivity values carry over 1:1.
const M_YAW := 0.022
const M_PITCH := 0.022

enum WindowMode { WINDOWED, BORDERLESS, FULLSCREEN }

## action -> [label, default physical key]
const ACTIONS := {
	"move_forward": ["Move forward", KEY_W],
	"move_back": ["Move back", KEY_S],
	"move_left": ["Strafe left", KEY_A],
	"move_right": ["Strafe right", KEY_D],
	"jump": ["Jump", KEY_SPACE],
	"duck": ["Duck", KEY_CTRL],
	"walk": ["Walk", KEY_SHIFT],
	"restart": ["Restart run", KEY_R],
	"inspect": ["Inspect knife", KEY_F],
	"menu": ["Menu", KEY_ESCAPE],
}

var player_name := "Player"

# Mouse
var sensitivity := 2.0
var invert_y := false
## Mouse wheel triggers a one-tick jump, like "bind mwheeldown +jump".
var scroll_jump := true

# Video
## Horizontal FOV at 4:3, the way CS measures it (CS:GO is 90).
var fov := 90.0
var window_mode := WindowMode.WINDOWED
## Vector2i.ZERO means the monitor's native resolution.
var resolution := Vector2i.ZERO
var vsync := false
## Frame rate cap; 0 = unlimited.
var max_fps := 0
var render_scale := 1.0
var msaa := 2
var shadows := true

# Viewmodel (hands and knife)
var show_viewmodel := true
## Like cl_righthand 0.
var viewmodel_left := false
## Like viewmodel_fov; measured like fov (horizontal at 4:3).
var viewmodel_fov := 68.0

# HUD
var show_speed := true
var show_timer := true
var show_crosshair := true
var show_net_info := true

# Last used
var address := "127.0.0.1"
var port := 27015
var map_path := "res://maps/surf_aurora.map"
var host_mode := ""

## action -> [type ("key"/"mouse"), code]
var binds := {}


func _ready() -> void:
	reset_binds()
	load_settings()
	apply_binds()
	if DisplayServer.get_name() != "headless":
		apply_video()


## Godot's Camera3D FOV is vertical; convert CS's 4:3 horizontal FOV to it.
## Widescreen then sees more at the sides (Hor+), exactly like CS.
func vertical_fov() -> float:
	return vertical_fov_for(fov)


func vertical_fov_for(horizontal_4_3: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(horizontal_4_3) / 2.0) * 3.0 / 4.0))


func reset_binds() -> void:
	binds.clear()
	for action in ACTIONS:
		binds[action] = ["key", ACTIONS[action][1]]


func set_bind(action: String, event: InputEvent) -> void:
	if event is InputEventKey:
		binds[action] = ["key", event.physical_keycode if event.physical_keycode else event.keycode]
	elif event is InputEventMouseButton:
		binds[action] = ["mouse", event.button_index]
	apply_binds()


func bind_text(action: String) -> String:
	var bind: Array = binds.get(action, [])
	if bind.is_empty():
		return "-"
	if bind[0] == "mouse":
		return {MOUSE_BUTTON_LEFT: "Mouse 1", MOUSE_BUTTON_RIGHT: "Mouse 2", MOUSE_BUTTON_MIDDLE: "Mouse 3",
			MOUSE_BUTTON_XBUTTON1: "Mouse 4", MOUSE_BUTTON_XBUTTON2: "Mouse 5"}.get(bind[1], "Mouse %d" % bind[1])
	return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(bind[1]))


func apply_binds() -> void:
	for action in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		var bind: Array = binds[action]
		if bind[0] == "mouse":
			var mouse := InputEventMouseButton.new()
			mouse.button_index = bind[1]
			InputMap.action_add_event(action, mouse)
		else:
			# Physical keys so WASD stays in the same place on AZERTY etc.
			var key := InputEventKey.new()
			key.physical_keycode = bind[1]
			InputMap.action_add_event(action, key)


## Common 16:9, 16:10 and 4:3 resolutions that fit on the current monitor.
func available_resolutions() -> Array[Vector2i]:
	var screen := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	var out: Array[Vector2i] = []
	for r in [Vector2i(3840, 2160), Vector2i(2560, 1600), Vector2i(2560, 1440), Vector2i(1920, 1200),
			Vector2i(1920, 1080), Vector2i(1680, 1050), Vector2i(1600, 900), Vector2i(1440, 900),
			Vector2i(1366, 768), Vector2i(1280, 1024), Vector2i(1280, 800), Vector2i(1280, 720),
			Vector2i(1024, 768), Vector2i(800, 600)]:
		if r.x <= screen.x and r.y <= screen.y and r != screen:
			out.append(r)
	return out


func apply_video() -> void:
	var screen_index := DisplayServer.window_get_current_screen()
	var screen := DisplayServer.screen_get_size(screen_index)
	var target := resolution if resolution != Vector2i.ZERO else screen
	target = target.min(screen)
	match window_mode:
		WindowMode.WINDOWED:
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(target)
			DisplayServer.window_set_position(DisplayServer.screen_get_position(screen_index) + (screen - target) / 2)
		WindowMode.BORDERLESS:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		WindowMode.FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = max_fps
	var viewport := get_viewport()
	# Fullscreen keeps the desktop resolution (sharp UI) and renders the 3D
	# scene at the chosen resolution instead.
	var scale := render_scale
	if window_mode != WindowMode.WINDOWED:
		scale *= clampf(float(target.x) / screen.x, 0.25, 1.0)
	viewport.scaling_3d_scale = scale
	viewport.msaa_3d = {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X, 8: Viewport.MSAA_8X}.get(msaa, Viewport.MSAA_2X)


## Call after changing any setting: applies, notifies listeners and saves.
func commit() -> void:
	apply_binds()
	if DisplayServer.get_name() != "headless":
		apply_video()
	changed.emit()
	save_settings()


const _SAVED := {
	"player": ["player_name"],
	"mouse": ["sensitivity", "invert_y", "scroll_jump"],
	"video": ["fov", "window_mode", "resolution", "vsync", "max_fps", "render_scale", "msaa", "shadows"],
	"viewmodel": ["show_viewmodel", "viewmodel_left", "viewmodel_fov"],
	"hud": ["show_speed", "show_timer", "show_crosshair", "show_net_info"],
	"last": ["address", "port", "map_path", "host_mode"],
	"input": ["binds"],
}


func load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	for section in _SAVED:
		for key in _SAVED[section]:
			var value: Variant = file.get_value(section, key, get(key))
			if typeof(value) == typeof(get(key)) or (typeof(get(key)) == TYPE_FLOAT and typeof(value) == TYPE_INT):
				set(key, value)
	for action in ACTIONS:
		if not binds.has(action):
			binds[action] = ["key", ACTIONS[action][1]]


func save_settings() -> void:
	var file := ConfigFile.new()
	for section in _SAVED:
		for key in _SAVED[section]:
			file.set_value(section, key, get(key))
	file.save(PATH)
