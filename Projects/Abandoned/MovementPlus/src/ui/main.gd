extends Node
## Entry point. Shows the main menu, or starts a dedicated server when run with
## --server, in a headless binary, or from a "dedicated_server" export.
##
## Dedicated server usage (arguments after "--" are passed to the game):
##   MovementPlus --headless -- --server --port=27015 --map=res://maps/surf_aurora.map --mode=surf --max-players=32
## Join a server straight from the command line (like Source's +connect):
##   MovementPlus -- --connect=127.0.0.1:27015

const MAP_DIR := "res://maps"

var _game: Game
var _backdrop: MenuBackdrop
var _menu_layer: CanvasLayer
var _menu: MainMenu
var _loading: Control
var _loading_label: Label


func _ready() -> void:
	var args := _parse_args()
	if args.has("server") or OS.has_feature("dedicated_server") or DisplayServer.get_name() == "headless":
		_start_dedicated(args)
		return
	get_window().title = "MovementPlus"
	_build_loading_screen()
	_open_menu("")
	if args.has("connect"):
		var parts: PackedStringArray = args["connect"].split(":")
		_join(parts[0], int(parts[1]) if parts.size() > 1 else 27015)


func _parse_args() -> Dictionary:
	var out := {}
	var raw := OS.get_cmdline_user_args()
	var i := 0
	while i < raw.size():
		var arg := raw[i]
		if arg.begins_with("--"):
			var key := arg.trim_prefix("--")
			if "=" in key:
				out[key.get_slice("=", 0)] = key.get_slice("=", 1)
			elif i + 1 < raw.size() and not raw[i + 1].begins_with("--"):
				out[key] = raw[i + 1]
				i += 1
			else:
				out[key] = "true"
		i += 1
	return out


static func list_maps() -> Array[Dictionary]:
	var maps: Array[Dictionary] = []
	# list_directory sees through import remaps, so this also works in exported builds.
	for file in ResourceLoader.list_directory(MAP_DIR):
		if file.get_extension() in ["map", "vmf"]:
			maps.append(GameMap.read_info(MAP_DIR.path_join(file)))
	# Easiest first; the sandbox map last.
	maps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da: int = a.difficulty if a.difficulty > 0 else 99
		var db: int = b.difficulty if b.difficulty > 0 else 99
		return da < db if da != db else a.title < b.title)
	return maps


#region Dedicated server

func _start_dedicated(args: Dictionary) -> void:
	var map_path: String = args.get("map", "res://maps/surf_aurora.map")
	var mode: String = args.get("mode", GameMap.read_info(map_path).mode)
	var port := int(args.get("port", 27015))
	var max_players := int(args.get("max-players", 32))
	_game = _new_game()
	var err := _game.start_server(map_path, mode, port, max_players, true)
	if err != OK:
		printerr("Failed to start server: %s" % error_string(err))
		get_tree().quit(1)

#endregion


#region Menu

func _open_menu(status: String) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_backdrop = MenuBackdrop.new()
	add_child(_backdrop)
	_menu_layer = CanvasLayer.new()
	_menu_layer.layer = 1
	add_child(_menu_layer)
	_menu = MainMenu.new()
	_menu.maps = list_maps()
	_menu.play_requested.connect(_play)
	_menu.host_requested.connect(_host)
	_menu.join_requested.connect(_join)
	_menu_layer.add_child(_menu)
	_menu.show_status(status)


func _close_menu() -> void:
	if _backdrop:
		_backdrop.queue_free()
		_backdrop = null
	if _menu_layer:
		_menu_layer.queue_free()
		_menu_layer = null
		_menu = null


func _build_loading_screen() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_loading = ColorRect.new()
	(_loading as ColorRect).color = Color(0.02, 0.03, 0.05)
	_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.theme = UiTheme.create()
	_loading.visible = false
	layer.add_child(_loading)
	_loading_label = UiTheme.label("", 32)
	_loading_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_loading_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading.add_child(_loading_label)


func _show_loading(text: String) -> void:
	_loading_label.text = text
	_loading.visible = true
	# Let the loading screen draw before the (blocking) map build.
	await get_tree().process_frame
	await get_tree().process_frame

#endregion


#region Starting and leaving games

func _new_game() -> Game:
	var game := Game.new()
	game.name = "Game"
	game.ended.connect(_on_game_ended)
	game.loaded.connect(_on_game_loaded)
	add_child(game)
	return game


func _on_game_loaded() -> void:
	if _loading:
		_loading.visible = false


func _play(map_path: String, mode: String) -> void:
	await _start_local(map_path, mode, 0, 1)


func _host(map_path: String, mode: String, port: int, max_players: int) -> void:
	Settings.port = port
	await _start_local(map_path, mode, port, max_players)


func _start_local(map_path: String, mode: String, port: int, max_players: int) -> void:
	Settings.map_path = map_path
	Settings.save_settings()
	await _show_loading("Loading %s..." % GameMap.read_info(map_path).title)
	_close_menu()
	_game = _new_game()
	var err := _game.start_server(map_path, mode, port, max_players, false)
	if err != OK:
		_fail("Could not start: %s" % error_string(err))


func _join(address: String, port: int) -> void:
	Settings.address = address
	Settings.port = port
	Settings.save_settings()
	await _show_loading("Connecting to %s:%d..." % [address, port])
	_close_menu()
	_game = _new_game()
	var err := _game.start_client(address, port)
	if err != OK:
		_fail("Could not connect: %s" % error_string(err))


func _fail(reason: String) -> void:
	if _game:
		_game.queue_free()
		_game = null
	_loading.visible = false
	_open_menu(reason)


func _on_game_ended(reason: String) -> void:
	if _game:
		_game.queue_free()
		_game = null
	if DisplayServer.get_name() == "headless":
		get_tree().quit()
		return
	_loading.visible = false
	_open_menu(reason)

#endregion
