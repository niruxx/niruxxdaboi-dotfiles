class_name MainMenu
extends Control
## Title screen: navigation on the left, Play / Multiplayer / Settings pages on the right.

signal play_requested(map_path: String, mode: String)
signal host_requested(map_path: String, mode: String, port: int, max_players: int)
signal join_requested(address: String, port: int)

const MODES := ["surf", "bhop", "csgo"]

var maps: Array[Dictionary] = []

var _content: PanelContainer
var _pages := {}
var _status: Label
var _selected := {}
var _details: VBoxContainer
var _mode_option: OptionButton


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.create()

	# Darken the left side so the menu reads over the flyover.
	var shade := TextureRect.new()
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.02, 0.03, 0.05, 0.92))
	gradient.set_color(1, Color(0.02, 0.03, 0.05, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill_to = Vector2(1, 0)
	shade.texture = tex
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.anchor_bottom = 1.0
	shade.offset_right = 760
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	add_child(_build_nav())

	_content = PanelContainer.new()
	_content.anchor_right = 1.0
	_content.anchor_bottom = 1.0
	_content.offset_left = 480
	_content.offset_top = 64
	_content.offset_right = -64
	_content.offset_bottom = -64
	_content.visible = false
	add_child(_content)

	_pages.play = _build_play_page()
	_pages.multiplayer = _build_multiplayer_page()
	var settings := SettingsPanel.new()
	settings.closed.connect(_show_page.bind(""))
	_pages.settings = _margin(settings)
	for page in _pages.values():
		page.visible = false
		_content.add_child(page)


## Shows a message (e.g. why the last game ended) under the menu buttons.
func show_status(text: String) -> void:
	_status.text = text


func _build_nav() -> Control:
	var nav := VBoxContainer.new()
	nav.anchor_bottom = 1.0
	nav.offset_left = 72
	nav.offset_top = 96
	nav.offset_bottom = -64
	nav.custom_minimum_size.x = 340
	nav.add_theme_constant_override("separation", 10)

	var title := UiTheme.label("MOVEMENT", 64)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	title.add_theme_constant_override("outline_size", 10)
	var plus := UiTheme.label("+", 64, UiTheme.ACCENT)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 4)
	title_row.add_child(title)
	title_row.add_child(plus)
	nav.add_child(title_row)
	nav.add_child(UiTheme.label("Surf · Bhop · Source movement", 18, UiTheme.TEXT_DIM))

	var gap := Control.new()
	gap.custom_minimum_size.y = 48
	nav.add_child(gap)

	for entry in [["Play", "play"], ["Multiplayer", "multiplayer"], ["Settings", "settings"]]:
		var b := UiTheme.button(entry[0].to_upper(), 300)
		b.add_theme_font_size_override("font_size", 26)
		b.pressed.connect(_show_page.bind(entry[1]))
		nav.add_child(b)
	var quit := UiTheme.button("QUIT", 300)
	quit.add_theme_font_size_override("font_size", 26)
	quit.pressed.connect(get_tree().quit)
	nav.add_child(quit)

	_status = UiTheme.label("", 16, UiTheme.ACCENT_WARM)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = 300
	nav.add_child(_status)

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav.add_child(fill)
	nav.add_child(UiTheme.label("v%s · Godot %s" % [ProjectSettings.get_setting("application/config/version", "0.1"),
		Engine.get_version_info().string], 13, UiTheme.TEXT_DIM))
	return nav


func _show_page(page_name: String) -> void:
	_content.visible = page_name != ""
	for key in _pages:
		_pages[key].visible = key == page_name


func _margin(child: Control) -> MarginContainer:
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 28)
	m.add_child(child)
	return m


#region Play

func _build_play_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 16)
	page.add_child(UiTheme.heading("Play"))

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 24)
	page.add_child(split)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 360
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var group := ButtonGroup.new()
	var first: Button
	var remembered: Button
	for info in maps:
		var card := _map_card(info, group)
		list.add_child(card)
		if first == null:
			first = card
		if info.path == Settings.map_path:
			remembered = card

	_details = VBoxContainer.new()
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.add_theme_constant_override("separation", 12)
	split.add_child(_details)

	var pick := remembered if remembered else first
	if pick:
		pick.button_pressed = true
		pick.pressed.emit()
	return _margin(page)


func _map_card(info: Dictionary, group: ButtonGroup) -> Button:
	var card := Button.new()
	card.toggle_mode = true
	card.button_group = group
	card.custom_minimum_size = Vector2(0, 76)
	card.pressed.connect(_select_map.bind(info))

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14
	row.offset_right = -14
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)

	var bar := ColorRect.new()
	bar.color = UiTheme.MODE_COLORS.get(info.mode, UiTheme.ACCENT)
	bar.custom_minimum_size = Vector2(5, 44)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)

	var text := VBoxContainer.new()
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(UiTheme.label(info.title, 22))
	text.add_child(UiTheme.label("%s  %s" % [UiTheme.MODE_NAMES.get(info.mode, info.mode),
		UiTheme.difficulty_text(info.difficulty)], 14, UiTheme.TEXT_DIM))
	row.add_child(text)

	var best := Records.best(info.path, info.mode)
	if best > 0.0:
		var pb := UiTheme.label(Records.format_time(best), 16, UiTheme.GOOD)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pb)
	for child in row.find_children("*", "Control", true, false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return card


func _select_map(info: Dictionary) -> void:
	_selected = info
	for child in _details.get_children():
		child.queue_free()

	var color: Color = UiTheme.MODE_COLORS.get(info.mode, UiTheme.ACCENT)
	var chip := UiTheme.label(" %s " % UiTheme.MODE_NAMES.get(info.mode, info.mode).to_upper(), 14, Color.BLACK)
	var chip_bg := PanelContainer.new()
	chip_bg.add_theme_stylebox_override("panel", UiTheme.box(color, 4, 6, 2))
	chip_bg.add_child(chip)
	chip_bg.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_details.add_child(chip_bg)

	var title := UiTheme.label(info.title, 44)
	_details.add_child(title)
	var meta := "Difficulty  %s" % UiTheme.difficulty_text(info.difficulty)
	if info.author != "":
		meta += "      by %s" % info.author
	_details.add_child(UiTheme.label(meta, 16, UiTheme.TEXT_DIM))
	if info.description != "":
		var desc := UiTheme.label(info.description, 18)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_details.add_child(desc)

	var best := Records.best(info.path, info.mode)
	_details.add_child(UiTheme.label("Personal best  %s" % (Records.format_time(best) if best > 0.0 else "—"), 18,
		UiTheme.GOOD if best > 0.0 else UiTheme.TEXT_DIM))

	_details.add_child(HSeparator.new())
	var physics_row := HBoxContainer.new()
	physics_row.add_theme_constant_override("separation", 12)
	physics_row.add_child(UiTheme.label("Physics", 18, UiTheme.TEXT_DIM))
	_mode_option = _mode_picker(info.mode)
	physics_row.add_child(_mode_option)
	_details.add_child(physics_row)

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_details.add_child(fill)
	var start := Button.new()
	start.text = "START"
	start.custom_minimum_size = Vector2(260, 64)
	start.size_flags_horizontal = Control.SIZE_SHRINK_END
	start.add_theme_font_size_override("font_size", 28)
	start.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.ACCENT.darkened(0.15), 8, 24, 12))
	start.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.ACCENT, 8, 24, 12))
	start.add_theme_color_override("font_color", Color.BLACK)
	start.add_theme_color_override("font_hover_color", Color.BLACK)
	start.pressed.connect(func() -> void: play_requested.emit(info.path, MODES[_mode_option.selected]))
	_details.add_child(start)


func _mode_picker(default_mode: String) -> OptionButton:
	var option := OptionButton.new()
	for m in MODES:
		option.add_item({"surf": "Surf  (sv_airaccelerate 150)", "bhop": "Bhop  (autohop, airaccelerate 1000)",
			"csgo": "CS:GO  (stock: stamina, speed cap)"}[m])
	option.selected = maxi(MODES.find(default_mode), 0)
	return option

#endregion


#region Multiplayer

func _build_multiplayer_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	page.add_child(UiTheme.heading("Multiplayer"))

	page.add_child(UiTheme.label("JOIN A SERVER", 14, UiTheme.ACCENT))
	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 12)
	var address := LineEdit.new()
	address.placeholder_text = "IP address or host:port"
	address.text = "%s:%d" % [Settings.address, Settings.port]
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_row.add_child(address)
	var join := UiTheme.button("Join", 140)
	var do_join := func() -> void:
		var parts := address.text.strip_edges().split(":")
		join_requested.emit(parts[0], int(parts[1]) if parts.size() > 1 else 27015)
	join.pressed.connect(do_join)
	address.text_submitted.connect(func(_t: String) -> void: do_join.call())
	join_row.add_child(join)
	page.add_child(join_row)

	page.add_child(HSeparator.new())
	page.add_child(UiTheme.label("HOST A GAME", 14, UiTheme.ACCENT))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	page.add_child(grid)

	var map_option := OptionButton.new()
	for info in maps:
		map_option.add_item("%s  (%s)" % [info.title, UiTheme.MODE_NAMES.get(info.mode, info.mode)])
	map_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mode_option := _mode_picker(maps[0].mode if not maps.is_empty() else "surf")
	map_option.item_selected.connect(func(i: int) -> void: mode_option.selected = maxi(MODES.find(maps[i].mode), 0))
	var port := SpinBox.new()
	port.min_value = 1024
	port.max_value = 65535
	port.value = Settings.port
	var max_players := SpinBox.new()
	max_players.min_value = 2
	max_players.max_value = 64
	max_players.value = 16
	for entry in [["Map", map_option], ["Physics", mode_option], ["Port (UDP)", port], ["Max players", max_players]]:
		grid.add_child(UiTheme.label(entry[0], 18, UiTheme.TEXT_DIM))
		grid.add_child(entry[1])

	var host := UiTheme.button("Host game", 200)
	host.pressed.connect(func() -> void:
		if maps.is_empty():
			return
		host_requested.emit(maps[map_option.selected].path, MODES[mode_option.selected], int(port.value), int(max_players.value)))
	page.add_child(host)
	var note := UiTheme.label("Friends join with your IP and this port. Open the UDP port in your firewall/router to host over the internet. For a dedicated server, see the README.", 14, UiTheme.TEXT_DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(note)
	return _margin(page)

#endregion
