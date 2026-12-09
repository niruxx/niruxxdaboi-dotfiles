class_name Hud
extends CanvasLayer
## In-game overlay: speedometer, run timer, finish banner and the pause menu.

var game: Game
var player: Player

var _root: Control
var _crosshair: Control
var _speed: Label
var _timer: Label
var _info: Label
var _map_title: Label
var _banner: VBoxContainer
var _banner_title: Label
var _banner_detail: Label
var _banner_time := 0.0
var _pause: Control
var _pause_main: Control
var _settings: SettingsPanel
var _last_speed := 0.0
var _speed_trend := 0.0
var _last_timer_state := MoveState.TimerState.NONE


func _ready() -> void:
	# Above the viewmodel (layer 0).
	layer = 2
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.create()
	add_child(_root)

	_crosshair = _build_crosshair()
	_root.add_child(_crosshair)

	_speed = _label(44, Control.PRESET_CENTER_BOTTOM, -150)
	_timer = _label(26, Control.PRESET_CENTER_BOTTOM, -96)
	_map_title = _label(18, Control.PRESET_CENTER_TOP, 18)
	_map_title.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_info = _label(14, Control.PRESET_TOP_LEFT, 10)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_info.grow_horizontal = Control.GROW_DIRECTION_END
	_info.position.x += 14

	_banner = VBoxContainer.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.position.y = 120
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_title = _label(40, Control.PRESET_CENTER_TOP, 0, _banner)
	_banner_detail = _label(22, Control.PRESET_CENTER_TOP, 0, _banner)
	_banner.modulate.a = 0.0
	_root.add_child(_banner)

	_build_pause_menu()
	_apply_settings()
	Settings.changed.connect(_apply_settings)
	_map_title.text = game.map.info.get("title", "")


func _label(size: int, preset: Control.LayoutPreset, offset_y: float, parent: Control = null) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent:
		parent.add_child(label)
		return label
	label.set_anchors_and_offsets_preset(preset)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.position.y += offset_y
	_root.add_child(label)
	return label


func _build_crosshair() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_CENTER)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for r in [Rect2(-1, -9, 2, 6), Rect2(-1, 3, 2, 6), Rect2(-9, -1, 6, 2), Rect2(3, -1, 6, 2)]:
		var outline := ColorRect.new()
		outline.color = Color(0, 0, 0, 0.6)
		outline.position = r.position - Vector2.ONE
		outline.size = r.size + Vector2(2, 2)
		c.add_child(outline)
		var bar := ColorRect.new()
		bar.color = Color(0.4, 1.0, 0.6)
		bar.position = r.position
		bar.size = r.size
		c.add_child(bar)
	return c


func _apply_settings() -> void:
	_crosshair.visible = Settings.show_crosshair
	_speed.visible = Settings.show_speed
	_timer.visible = Settings.show_timer
	_info.visible = Settings.show_net_info


#region Pause menu

func _build_pause_menu() -> void:
	_pause = ColorRect.new()
	(_pause as ColorRect).color = Color(0.01, 0.02, 0.04, 0.6)
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.visible = false
	_root.add_child(_pause)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_pause.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	panel.add_child(margin)

	_pause_main = VBoxContainer.new()
	_pause_main.add_theme_constant_override("separation", 10)
	_pause_main.custom_minimum_size.x = 340
	margin.add_child(_pause_main)
	_pause_main.add_child(UiTheme.heading("Paused"))
	for entry in [["Resume", _set_paused.bind(false)], ["Restart run", _restart], ["Settings", _open_settings],
			["Leave game", func() -> void: game.leave()]]:
		var b := UiTheme.button(entry[0])
		b.pressed.connect(entry[1])
		_pause_main.add_child(b)

	_settings = SettingsPanel.new()
	_settings.custom_minimum_size = Vector2(760, 560)
	_settings.visible = false
	_settings.closed.connect(func() -> void:
		_settings.visible = false
		_pause_main.visible = true)
	margin.add_child(_settings)


func _open_settings() -> void:
	_pause_main.visible = false
	_settings.visible = true


func _restart() -> void:
	if player:
		player.sampler.request_restart()
	_set_paused(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		if _settings.visible:
			_settings.closed.emit()
		else:
			_set_paused(not _pause.visible)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not _pause.visible \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		# Only re-capture when needed: re-applying capture on every click can make
		# the OS refocus the window, which drops held movement keys.
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _set_paused(paused: bool) -> void:
	# The simulation keeps running (it's multiplayer); this only frees the mouse.
	_pause.visible = paused
	_settings.visible = false
	_pause_main.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED

#endregion


func _process(delta: float) -> void:
	if player == null:
		return
	var s := player.state
	var speed := Vector2(s.velocity.x, s.velocity.y).length()
	_speed_trend = lerpf(_speed_trend, speed - _last_speed, minf(delta * 10.0, 1.0))
	_last_speed = speed
	_speed.text = "%d" % roundi(speed)
	var tint := UiTheme.TEXT
	if _speed_trend > 0.5:
		tint = UiTheme.GOOD
	elif _speed_trend < -0.5:
		tint = UiTheme.BAD
	_speed.add_theme_color_override("font_color", tint)

	var seconds := s.timer_ticks / float(game.config.tickrate)
	match s.timer_state:
		MoveState.TimerState.IN_START:
			_timer.text = "Leave the start zone to begin"
		MoveState.TimerState.RUNNING:
			_timer.text = Records.format_time(seconds)
		MoveState.TimerState.FINISHED:
			_timer.text = Records.format_time(seconds)
		_:
			_timer.text = ""
	if s.timer_state == MoveState.TimerState.FINISHED and _last_timer_state == MoveState.TimerState.RUNNING:
		_on_finished(seconds)
	_last_timer_state = s.timer_state

	_banner_time = maxf(_banner_time - delta, 0.0)
	_banner.modulate.a = clampf(_banner_time, 0.0, 1.0)

	if _info.visible:
		var lines := PackedStringArray(["%d fps" % Engine.get_frames_per_second(),
			"%s · %d tick" % [UiTheme.MODE_NAMES.get(game.mode, game.mode), game.config.tickrate]])
		var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		if peer and not multiplayer.is_server():
			var server := peer.get_peer(1)
			if server:
				lines.append("%d ms" % server.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
		if game.players.size() > 1:
			lines.append("%d players" % game.players.size())
		_info.text = "\n".join(lines)


func _on_finished(seconds: float) -> void:
	var previous := Records.submit(game.map.path, game.mode, seconds)
	_banner_title.text = "FINISHED  %s" % Records.format_time(seconds)
	if previous <= 0.0:
		_banner_detail.text = "First completion!"
		_banner_detail.add_theme_color_override("font_color", UiTheme.GOOD)
	elif seconds < previous:
		_banner_detail.text = "New personal best!  -%.3f" % (previous - seconds)
		_banner_detail.add_theme_color_override("font_color", UiTheme.GOOD)
	else:
		_banner_detail.text = "Personal best %s  (+%.3f)" % [Records.format_time(previous), seconds - previous]
		_banner_detail.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_banner_detail.text += "      Press %s to run again" % Settings.bind_text("restart")
	_banner_time = 6.0
