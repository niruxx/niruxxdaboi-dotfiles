class_name SettingsPanel
extends VBoxContainer
## Settings screen used by the main menu and the pause menu.
## Every change is applied and saved immediately.

signal closed

var _rebinding := ""
var _bind_buttons := {}
## Video changes wait here until Apply is pressed.
var _pending := {}
var _apply_button: Button
var _tabs: TabContainer


func _ready() -> void:
	_build()


func _build() -> void:
	add_theme_constant_override("separation", 14)
	var top := HBoxContainer.new()
	top.add_child(UiTheme.heading("Settings"))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var back := UiTheme.button("Back")
	back.pressed.connect(_on_back)
	top.add_child(back)
	add_child(top)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_tabs)
	_tabs.add_child(_gameplay_tab())
	_tabs.add_child(_mouse_tab())
	_tabs.add_child(_video_tab())
	_tabs.add_child(_controls_tab())


## Leaving with unapplied video changes discards them (the controls are rebuilt
## so they show the real current values next time).
func _on_back() -> void:
	if not _pending.is_empty():
		_pending.clear()
		var tab := _tabs.current_tab
		for child in get_children():
			remove_child(child)
			child.queue_free()
		_build()
		_tabs.current_tab = tab
	closed.emit()


func _apply_pending() -> void:
	for key in _pending:
		Settings.set(key, _pending[key])
	_pending.clear()
	Settings.commit()
	_apply_button.disabled = true


#region Tabs

func _gameplay_tab() -> Control:
	var page := _page("Gameplay")
	var name_edit := LineEdit.new()
	name_edit.text = Settings.player_name
	name_edit.max_length = 32
	name_edit.text_changed.connect(func(t: String) -> void: _apply("player_name", t))
	_row(page, "Player name", name_edit)
	_section(page, "Viewmodel")
	_toggle(page, "Show hands and knife", "show_viewmodel")
	_toggle(page, "Left-handed", "viewmodel_left")
	_slider(page, "Viewmodel FOV", "viewmodel_fov", 54.0, 90.0, 1.0, "Like viewmodel_fov in CS (68 by default)")
	var tip := UiTheme.label("Press %s in game to inspect your knife." % Settings.bind_text("inspect"), 14, UiTheme.TEXT_DIM)
	page.add_child(tip)
	_section(page, "HUD")
	_toggle(page, "Speedometer", "show_speed")
	_toggle(page, "Run timer", "show_timer")
	_toggle(page, "Crosshair", "show_crosshair")
	_toggle(page, "FPS and ping", "show_net_info")
	return page.get_parent().get_parent()


func _mouse_tab() -> Control:
	var page := _page("Mouse")
	_slider(page, "Sensitivity", "sensitivity", 0.1, 10.0, 0.01, "Same scale as CS:GO / CS2")
	_toggle(page, "Invert vertical look", "invert_y")
	_toggle(page, "Jump with mouse wheel", "scroll_jump")
	var note := UiTheme.label("Mouse wheel jumping sends a one-tick jump per notch, like \"bind mwheeldown +jump\" in CS.", 14, UiTheme.TEXT_DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(note)
	return page.get_parent().get_parent()


func _video_tab() -> Control:
	var page := _page("Video")
	var screen := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	var res_labels := ["Native (%dx%d)" % [screen.x, screen.y]]
	var res_values: Array = [Vector2i.ZERO]
	for r in Settings.available_resolutions():
		res_labels.append("%dx%d" % [r.x, r.y])
		res_values.append(r)
	_choice(page, "Resolution", "resolution", res_labels, res_values, true,
		"Windowed: window size. Fullscreen: 3D render resolution (the UI stays at desktop resolution).")
	_choice(page, "Window", "window_mode", ["Windowed", "Borderless fullscreen", "Exclusive fullscreen"], [0, 1, 2], true)
	_toggle(page, "V-Sync", "vsync", true)
	_slider(page, "FPS cap", "max_fps", 0, 1000, 1, "0 = unlimited. Values from 1 to 29 count as 30.", true)
	_slider(page, "Render scale", "render_scale", 0.5, 1.0, 0.05, "Lower for more FPS", true)
	_choice(page, "Anti-aliasing", "msaa", ["Off", "MSAA 2x", "MSAA 4x", "MSAA 8x"], [0, 2, 4, 8], true)
	_toggle(page, "Shadows", "shadows", true)
	_apply_button = Button.new()
	_apply_button.text = "Apply"
	_apply_button.custom_minimum_size = Vector2(160, 44)
	_apply_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_apply_button.disabled = true
	_apply_button.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.ACCENT.darkened(0.15), 6, 14, 10))
	_apply_button.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.ACCENT, 6, 14, 10))
	_apply_button.add_theme_color_override("font_color", Color.BLACK)
	_apply_button.add_theme_color_override("font_hover_color", Color.BLACK)
	_apply_button.pressed.connect(_apply_pending)
	page.add_child(_apply_button)
	_section(page, "View")
	_slider(page, "Field of view", "fov", 70.0, 110.0, 1.0, "CS-style horizontal FOV at 4:3 (CS:GO uses 90)")
	return page.get_parent().get_parent()


func _controls_tab() -> Control:
	var page := _page("Controls")
	for action in Settings.ACTIONS:
		var b := Button.new()
		b.custom_minimum_size.x = 180
		b.pressed.connect(_start_rebind.bind(action))
		_bind_buttons[action] = b
		_row(page, Settings.ACTIONS[action][0], b)
	_refresh_binds()
	var reset := UiTheme.button("Reset to defaults")
	reset.pressed.connect(func() -> void:
		Settings.reset_binds()
		Settings.commit()
		_refresh_binds())
	page.add_child(reset)
	return page.get_parent().get_parent()

#endregion


#region Rebinding

func _start_rebind(action: String) -> void:
	_rebinding = action
	_bind_buttons[action].text = "Press a key..."


func _input(event: InputEvent) -> void:
	if _rebinding == "" or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return
	if event is InputEventKey or event is InputEventMouseButton:
		# Escape cancels, except when rebinding the menu key itself.
		if not (event is InputEventKey and event.physical_keycode == KEY_ESCAPE and _rebinding != "menu"):
			Settings.set_bind(_rebinding, event)
			Settings.commit()
		_rebinding = ""
		_refresh_binds()
		get_viewport().set_input_as_handled()


func _refresh_binds() -> void:
	for action in _bind_buttons:
		_bind_buttons[action].text = Settings.bind_text(action)

#endregion


#region Row builders

## A scrollable page; returns the inner VBox to add rows to.
func _page(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 12)
	scroll.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	return box


func _section(page: VBoxContainer, text: String) -> void:
	page.add_child(HSeparator.new())
	page.add_child(UiTheme.label(text.to_upper(), 14, UiTheme.ACCENT))


func _row(page: VBoxContainer, text: String, control: Control, hint := "") -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var label := UiTheme.label(text)
	label.custom_minimum_size.x = 220
	label.tooltip_text = hint
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.tooltip_text = hint
	row.add_child(control)
	page.add_child(row)


func _toggle(page: VBoxContainer, text: String, key: String, staged := false) -> void:
	var check := CheckButton.new()
	check.button_pressed = Settings.get(key)
	check.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	check.toggled.connect(func(on: bool) -> void: _apply(key, on, staged))
	_row(page, text, check)


func _slider(page: VBoxContainer, text: String, key: String, lo: float, hi: float, step: float, hint := "", staged := false) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	var slider := HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.value = Settings.get(key)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var spin := SpinBox.new()
	spin.min_value = lo
	spin.max_value = hi
	spin.step = step
	spin.value = Settings.get(key)
	spin.custom_minimum_size.x = 110
	slider.value_changed.connect(func(v: float) -> void:
		spin.set_value_no_signal(v)
		_apply(key, _typed(key, v), staged))
	spin.value_changed.connect(func(v: float) -> void:
		slider.set_value_no_signal(v)
		_apply(key, _typed(key, v), staged))
	box.add_child(slider)
	box.add_child(spin)
	_row(page, text, box, hint)


func _choice(page: VBoxContainer, text: String, key: String, labels: Array, values: Array, staged := false, hint := "") -> void:
	var option := OptionButton.new()
	for l in labels:
		option.add_item(l)
	option.selected = maxi(values.find(Settings.get(key)), 0)
	option.item_selected.connect(func(i: int) -> void: _apply(key, values[i], staged))
	_row(page, text, option, hint)


func _apply(key: String, value: Variant, staged := false) -> void:
	if staged:
		_pending[key] = value
		_apply_button.disabled = false
		return
	Settings.set(key, value)
	Settings.commit()


## Sliders give floats; keep int settings (like the FPS cap) as ints.
static func _typed(key: String, v: float) -> Variant:
	if typeof(Settings.get(key)) == TYPE_INT:
		var i := roundi(v)
		return 30 if key == "max_fps" and i > 0 and i < 30 else i
	return v

#endregion
