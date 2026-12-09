class_name GameMap
extends RefCounted
## Gameplay data for a loaded map: solid brushes, trigger brushes, spawns and
## teleport destinations, all in Source units.
##
## Loaded from the same .map (TrenchBroom, J.A.C.K.) or .vmf (Hammer) file that
## func_godot builds the visuals from, so collision and visuals always agree.

const VISUAL_SETTINGS := "res://map_config/map_settings.tres"

## Brush entities that never block the player.
const NON_SOLID_CLASSES := ["func_illusionary", "func_detail_illusionary"]
const TRIGGER_PREFIX := "trigger_"
const SPAWN_CLASSES := ["info_player_start", "info_player_deathmatch",
	"info_player_counterterrorist", "info_player_terrorist"]

var path := ""
## Menu info from the worldspawn keys; see read_info().
var info := {}
var world := BrushWorld.new()
var triggers := BrushWorld.new()
## Array of {origin: Vector3, pitch: float, yaw: float}
var spawns: Array[Dictionary] = []
## targetname -> {origin, pitch, yaw}
var destinations := {}


static func load_from_file(map_path: String) -> GameMap:
	var visual_settings: FuncGodotMapSettings = load(VISUAL_SETTINGS)
	# Same entity definitions, but no scaling, so planes come out in Source units.
	var settings: FuncGodotMapSettings = visual_settings.duplicate()
	settings.inverse_scale_factor = 1.0

	var data := FuncGodotParser.new().parse_map_data(map_path, settings)
	if data.entities.is_empty():
		push_error("Map %s has no entities or failed to parse" % map_path)
		return null

	var map := GameMap.new()
	map.path = map_path
	for entity in data.entities:
		var props: Dictionary = entity.properties
		var classname := str(props.get("classname", ""))
		if classname == "worldspawn":
			map.info = _info_from(map_path, props)
		if not entity.brushes.is_empty():
			if classname in NON_SOLID_CLASSES:
				continue
			var target := map.triggers if classname.begins_with(TRIGGER_PREFIX) else map.world
			for brush in entity.brushes:
				if not brush.origin:
					target.add_brush(brush.planes, props)
		elif classname in SPAWN_CLASSES:
			map.spawns.append(_point(props))
		elif classname == "info_teleport_destination" or classname == "info_target":
			map.destinations[str(props.get("targetname", ""))] = _point(props)

	if map.spawns.is_empty():
		push_warning("Map %s has no info_player_start, spawning at the origin" % map_path)
		map.spawns.append({origin = Vector3.ZERO, pitch = 0.0, yaw = 0.0})
	return map


## Title, author, mode, difficulty, sky and description of a map, read cheaply
## from its worldspawn keys (no geometry is built). Works in exported builds.
static func read_info(map_path: String) -> Dictionary:
	var props := {}
	var resource: Variant = load(map_path) if ResourceLoader.exists(map_path) else null
	var text: String = resource.map_data if resource is QuakeMapFile else FileAccess.get_file_as_string(map_path)
	var depth := 0
	for line in text.split("\n"):
		line = line.strip_edges()
		if line.begins_with("{"):
			depth += 1
			if depth > 1:
				break
		elif line.begins_with("\"") and depth == 1:
			var parts := line.split("\" \"")
			if parts.size() == 2:
				props[parts[0].trim_prefix("\"")] = parts[1].trim_suffix("\"")
	return _info_from(map_path, props)


static func _info_from(map_path: String, props: Dictionary) -> Dictionary:
	var file_name := map_path.get_file().get_basename()
	var fallback := file_name.get_slice("_", 1).capitalize() if "_" in file_name else file_name.capitalize()
	var mode := str(props.get("_mode", "surf"))
	return {
		path = map_path,
		title = str(props.get("message", "")) if str(props.get("message", "")) != "" else fallback,
		author = str(props.get("_author", "")),
		mode = mode if mode in MoveConfig.PRESETS else "surf",
		difficulty = clampi(int(str(props.get("_difficulty", "1"))), 0, 5),
		sky = str(props.get("_sky", "day")),
		description = str(props.get("_description", "")),
	}


## Builds the visual-only map scene (meshes and materials) under parent.
static func build_visuals(map_path: String, parent: Node3D) -> FuncGodotMap:
	var node := FuncGodotMap.new()
	node.name = "MapVisuals"
	node.map_settings = load(VISUAL_SETTINGS)
	node.local_map_file = map_path
	# Faces are cut from a "hyperplane" this many meters wide; surf maps are
	# long (20k+ units), so use the largest size func_godot offers.
	node.hyperplane_size = 2048.0
	parent.add_child(node)
	node.build()
	return node


static func _point(props: Dictionary) -> Dictionary:
	var origin := _vec3(props.get("origin", Vector3.ZERO))
	var pitch := 0.0
	var yaw := 0.0
	if props.has("angles"):
		var angles := _vec3(props["angles"])
		pitch = angles.x
		yaw = angles.y
	elif props.has("angle"):
		yaw = float(props["angle"])
	return {origin = origin, pitch = pitch, yaw = yaw}


static func _vec3(value: Variant) -> Vector3:
	if value is Vector3:
		return value
	var parts := str(value).split_floats(" ", false)
	if parts.size() < 3:
		return Vector3.ZERO
	return Vector3(parts[0], parts[1], parts[2])
