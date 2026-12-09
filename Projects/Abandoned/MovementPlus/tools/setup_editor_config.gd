extends SceneTree
## Generates the map pipeline config: dev textures, entity definitions (FGD),
## func_godot map settings, and the TrenchBroom game config.
##
## Run from the project folder after changing entities:
##   godot --headless --import
##   godot --headless -s res://tools/setup_editor_config.gd
##
## Output for TrenchBroom lands in editor_config/trenchbroom/MovementPlus.
## Copy that folder into TrenchBroom's games folder (see README).

const CONFIG_DIR := "res://map_config"
const TB_EXPORT_DIR := "res://editor_config/trenchbroom/MovementPlus"
const INCHES_PER_METER := 39.3700787

## name -> [base color, line color]
const DEV_TEXTURES := {
	"dev/grey": [Color(0.55, 0.55, 0.57), Color(0.42, 0.42, 0.45)],
	"dev/dark": [Color(0.25, 0.26, 0.29), Color(0.18, 0.19, 0.21)],
	"dev/orange": [Color(0.92, 0.55, 0.2), Color(0.75, 0.42, 0.12)],
	"dev/blue": [Color(0.24, 0.47, 0.85), Color(0.16, 0.34, 0.66)],
	"dev/green": [Color(0.3, 0.72, 0.38), Color(0.2, 0.55, 0.27)],
	"special/clip": [Color(0.6, 0.2, 0.6, 0.6), Color(0.4, 0.1, 0.4, 0.6)],
	"special/skip": [Color(0.8, 0.8, 0.2, 0.6), Color(0.6, 0.6, 0.1, 0.6)],
	"special/origin": [Color(0.9, 0.4, 0.1, 0.6), Color(0.7, 0.3, 0.05, 0.6)],
	"special/trigger": [Color(0.95, 0.6, 0.1, 0.5), Color(0.8, 0.45, 0.05, 0.5)],
}


func _initialize() -> void:
	_make_textures()
	_make_theme_textures()
	var fgd := _make_fgd()
	_make_map_settings(fgd)
	_make_trenchbroom_config(fgd)
	print("Editor config generated.")
	quit()


func _make_textures() -> void:
	for tex_name in DEV_TEXTURES:
		var path := "res://textures/%s.png" % tex_name
		if FileAccess.file_exists(path):
			continue
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var base: Color = DEV_TEXTURES[tex_name][0]
		var line: Color = DEV_TEXTURES[tex_name][1]
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var c := base
				if x % 64 == 0 or y % 64 == 0:
					c = line
				elif x % 16 == 0 or y % 16 == 0:
					c = base.lerp(line, 0.45)
				img.set_pixel(x, y, c)
		img.save_png(path)
		print("Wrote ", path)


## Themed textures used by the bundled maps. Procedural so the repo needs no
## binary art sources; replace any PNG with real art and maps pick it up.
func _make_theme_textures() -> void:
	var rng := RandomNumberGenerator.new()
	var ramps := {
		"ramp_cyan": Color(0.16, 0.62, 0.86), "ramp_magenta": Color(0.78, 0.22, 0.62),
		"ramp_orange": Color(0.95, 0.52, 0.16), "ramp_lime": Color(0.45, 0.78, 0.22),
	}
	for tex_name in ramps:
		_theme_texture(tex_name, func(x: int, y: int) -> Color:
			var c: Color = ramps[tex_name]
			c = c.lightened(0.12 * sin(y / 128.0 * TAU) + 0.05)
			if y % 32 < 2:
				c = c.lightened(0.35)
			return c.darkened(rng.randf() * 0.05))
	_theme_texture("platform", func(x: int, y: int) -> Color:
		var c := Color(0.72, 0.73, 0.76).darkened(rng.randf() * 0.06)
		return c.darkened(0.25) if x % 128 < 2 or y % 128 < 2 else c)
	_theme_texture("start", func(x: int, y: int) -> Color:
		var c := Color(0.36, 0.7, 0.45).darkened(rng.randf() * 0.06)
		return c.darkened(0.3) if x % 64 < 2 or y % 64 < 2 else c)
	_theme_texture("wall", func(x: int, y: int) -> Color:
		var c := Color(0.2, 0.22, 0.27).darkened(rng.randf() * 0.1)
		var row := y / 32
		var bx := (x + (16 if row % 2 else 0)) % 64
		return c.darkened(0.35) if y % 32 < 2 or bx < 2 else c)
	_theme_texture("trim", func(x: int, y: int) -> Color:
		return Color(0.98, 0.78, 0.16) if (x + y) % 64 < 32 else Color(0.12, 0.12, 0.14))
	_theme_texture("block", func(x: int, y: int) -> Color:
		var edge := mini(mini(x, 127 - x), mini(y, 127 - y))
		return Color(0.15, 0.13, 0.1) if edge < 6 else Color(0.98, 0.8, 0.24).darkened(rng.randf() * 0.06))
	_theme_texture("block_alt", func(x: int, y: int) -> Color:
		var edge := mini(mini(x, 127 - x), mini(y, 127 - y))
		return Color(0.1, 0.12, 0.18) if edge < 6 else Color(0.55, 0.78, 0.98).darkened(rng.randf() * 0.06))
	_theme_texture("finish", func(x: int, y: int) -> Color:
		return Color(0.95, 0.95, 0.95) if (x / 16 + y / 16) % 2 == 0 else Color(0.08, 0.08, 0.08))


func _theme_texture(tex_name: String, pixel: Callable) -> void:
	var path := "res://textures/theme/%s.png" % tex_name
	if FileAccess.file_exists(path):
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			img.set_pixel(x, y, pixel.call(x, y))
	img.save_png(path)
	print("Wrote ", path)


func _point(classname: String, description: String, props: Dictionary, size: AABB, color: Color) -> FuncGodotFGDPointClass:
	var def := FuncGodotFGDPointClass.new()
	def.classname = classname
	def.description = description
	def.class_properties.assign(props)
	def.meta_properties.assign({"size": size, "color": color})
	def.node_class = "Marker3D"
	return _save(def, classname)


func _trigger(classname: String, description: String, props: Dictionary) -> FuncGodotFGDSolidClass:
	var def := FuncGodotFGDSolidClass.new()
	def.classname = classname
	def.description = description
	def.class_properties.assign(props)
	def.meta_properties.assign({"color": Color(0.95, 0.6, 0.1)})
	def.node_class = "Node3D"
	def.spawn_type = FuncGodotFGDSolidClass.SpawnType.ENTITY
	def.build_visuals = false
	def.collision_shape_type = FuncGodotFGDSolidClass.CollisionShapeType.NONE
	return _save(def, classname)


func _save(res: Resource, file_name: String) -> Resource:
	var path := "%s/entities/%s.tres" % [CONFIG_DIR, file_name]
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	ResourceSaver.save(res, path)
	return load(path)


func _make_fgd() -> FuncGodotFGDFile:
	var player_size := AABB(Vector3(-16, -16, 0), Vector3(16, 16, 72))
	var marker_size := AABB(Vector3(-8, -8, -8), Vector3(8, 8, 8))
	# Worldspawn carries the map's menu info (title, mode, difficulty, sky).
	var worldspawn: FuncGodotFGDSolidClass = load("res://addons/func_godot/fgd/worldspawn.tres").duplicate()
	worldspawn.class_properties.assign({
		"message": "", "_author": "", "_description": "",
		"_mode": "surf", "_difficulty": "1", "_sky": "day",
	})
	worldspawn.class_property_descriptions.assign({
		"message": "Map title shown in the menu",
		"_mode": "Default mode: surf, bhop or csgo",
		"_difficulty": "1 (easy) to 5 (hard)",
		"_sky": "Lighting preset: day, sunset, dusk or night",
	})
	worldspawn.collision_shape_type = FuncGodotFGDSolidClass.CollisionShapeType.NONE
	var defs: Array[Resource] = [
		_save(worldspawn, "worldspawn"),
		_point("info_player_start", "Player spawn point. The first one is also where R (restart) sends you.",
			{"angle": 0.0}, player_size, Color(0.2, 0.9, 0.2)),
		_point("info_teleport_destination", "Where a trigger_teleport sends the player. Name it with targetname.",
			{"targetname": "", "angle": 0.0}, player_size, Color(0.9, 0.9, 0.2)),
		_trigger("trigger_teleport", "Teleports the player to the info_teleport_destination named by target and stops them.",
			{"target": ""}),
		_trigger("trigger_timer_start", "Run timer start zone. The timer starts when you leave it.", {}),
		_trigger("trigger_timer_end", "Run timer end zone.", {}),
	]
	var fgd := FuncGodotFGDFile.new()
	fgd.fgd_name = "MovementPlus"
	# func_godot's stock entities, minus its worldspawn (ours replaces it).
	var base: FuncGodotFGDFile = load("res://addons/func_godot/fgd/func_godot_fgd.tres")
	var stock: Array[Resource] = []
	for def in base.entity_definitions:
		if def.classname != "worldspawn":
			stock.append(def)
	fgd.entity_definitions = stock + defs
	var path := CONFIG_DIR + "/movementplus_fgd.tres"
	ResourceSaver.save(fgd, path)
	return load(path)


func _make_map_settings(fgd: FuncGodotFGDFile) -> void:
	var settings := FuncGodotMapSettings.new()
	# 1 map unit = 1 inch, matching Source/CS scale.
	settings.inverse_scale_factor = INCHES_PER_METER
	settings.entity_fgd = fgd
	settings.base_texture_dir = "res://textures"
	settings.clip_texture = "special/clip"
	settings.skip_texture = "special/skip"
	settings.origin_texture = "special/origin"
	# Maps are built at runtime, where res:// is read-only.
	settings.save_generated_materials = false
	ResourceSaver.save(settings, CONFIG_DIR + "/map_settings.tres")


func _tag(base_path: String, pattern: String, file_name: String) -> TrenchBroomTag:
	var tag: TrenchBroomTag = load(base_path).duplicate()
	if tag.tag_match_type == TrenchBroomTag.TagMatchType.CLASSNAME:
		tag.texture_name = pattern
	else:
		tag.tag_pattern = pattern
	return _save(tag, file_name)


func _make_trenchbroom_config(fgd: FuncGodotFGDFile) -> void:
	var tags_dir := "res://addons/func_godot/game_config/trenchbroom/"
	var config := TrenchBroomGameConfig.new()
	config.game_name = "MovementPlus"
	config.icon = load("res://icon.svg")
	config.fgd_file = fgd
	config.textures_root_folder = "textures"
	config.entity_scale = "1"
	config.brush_tags = [_tag(tags_dir + "tb_brush_tag_trigger.tres", "special/trigger", "tag_trigger")]
	config.brushface_tags = [
		_tag(tags_dir + "tb_face_tag_clip.tres", "special/clip", "tag_clip"),
		_tag(tags_dir + "tb_face_tag_skip.tres", "special/skip", "tag_skip"),
		_tag(tags_dir + "tb_face_tag_origin.tres", "special/origin", "tag_origin"),
	]
	config.default_uv_scale = Vector2(1, 1)
	ResourceSaver.save(config, CONFIG_DIR + "/trenchbroom_config.tres")

	var out_dir := ProjectSettings.globalize_path(TB_EXPORT_DIR)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var cfg_file := FileAccess.open(out_dir.path_join("GameConfig.cfg"), FileAccess.WRITE)
	cfg_file.store_string(config._build_class_text())
	cfg_file.close()
	var icon := config.icon.get_image()
	icon.resize(32, 32, Image.INTERPOLATE_LANCZOS)
	icon.save_png(out_dir.path_join("icon.png"))
	fgd.do_export_file(FuncGodotFGDFile.FuncGodotTargetMapEditors.TRENCHBROOM, out_dir)
	print("TrenchBroom config exported to ", out_dir)
