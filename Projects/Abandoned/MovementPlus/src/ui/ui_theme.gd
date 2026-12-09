class_name UiTheme
extends RefCounted
## The game's look, built in code so every screen shares it.

const ACCENT := Color(0.3, 0.79, 0.94)
const ACCENT_WARM := Color(1.0, 0.62, 0.25)
const TEXT := Color(0.93, 0.95, 0.98)
const TEXT_DIM := Color(0.62, 0.67, 0.76)
const PANEL := Color(0.06, 0.07, 0.1, 0.88)
const PANEL_LIGHT := Color(0.12, 0.14, 0.19, 0.95)
const GOOD := Color(0.42, 0.9, 0.55)
const BAD := Color(1.0, 0.42, 0.42)

const MODE_COLORS := {"surf": Color(0.3, 0.79, 0.94), "bhop": Color(1.0, 0.75, 0.25), "csgo": Color(0.75, 0.6, 1.0)}
const MODE_NAMES := {"surf": "Surf", "bhop": "Bhop", "csgo": "CS:GO"}


static func create() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18

	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", TEXT_DIM.darkened(0.3))

	t.set_stylebox("panel", "PanelContainer", box(PANEL, 10))
	t.set_stylebox("panel", "Panel", box(PANEL, 10))

	var normal := box(Color(1, 1, 1, 0.06), 6, 14, 10)
	var hover := box(Color(1, 1, 1, 0.14), 6, 14, 10)
	hover.border_color = ACCENT
	hover.border_width_left = 3
	var pressed := box(ACCENT.darkened(0.35), 6, 14, 10)
	var focus := box(Color(0, 0, 0, 0), 6, 14, 10)
	focus.border_color = ACCENT.darkened(0.2)
	focus.set_border_width_all(1)
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, normal)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("hover_pressed", type, pressed)
		t.set_stylebox("focus", type, focus)
		t.set_stylebox("disabled", type, box(Color(1, 1, 1, 0.03), 6, 14, 10))

	# Toggle switches draw their own icon; keep their background invisible.
	var clear := box(Color(0, 0, 0, 0), 6, 4, 4)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		t.set_stylebox(state, "CheckButton", clear)

	var field := box(Color(0, 0, 0, 0.35), 6, 10, 8)
	field.border_color = Color(1, 1, 1, 0.12)
	field.set_border_width_all(1)
	var field_focus := field.duplicate()
	field_focus.border_color = ACCENT
	for type in ["LineEdit", "SpinBox"]:
		t.set_stylebox("normal", type, field)
		t.set_stylebox("focus", type, field_focus)
	t.set_color("font_color", "LineEdit", TEXT)

	t.set_stylebox("panel", "TabContainer", box(PANEL_LIGHT, 8, 16, 16))
	t.set_stylebox("tab_selected", "TabBar", box(PANEL_LIGHT, 6, 18, 10))
	t.set_stylebox("tab_unselected", "TabBar", box(Color(1, 1, 1, 0.04), 6, 18, 10))
	t.set_stylebox("tab_hovered", "TabBar", box(Color(1, 1, 1, 0.1), 6, 18, 10))
	t.set_color("font_selected_color", "TabBar", ACCENT)
	t.set_color("font_unselected_color", "TabBar", TEXT_DIM)
	t.set_color("font_hovered_color", "TabBar", TEXT)

	var slider := box(Color(1, 1, 1, 0.15), 3, 0, 3)
	t.set_stylebox("slider", "HSlider", slider)
	t.set_stylebox("grabber_area", "HSlider", box(ACCENT.darkened(0.2), 3, 0, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT, 3, 0, 3))

	t.set_stylebox("panel", "PopupMenu", box(PANEL_LIGHT, 6, 6, 6))
	t.set_stylebox("hover", "PopupMenu", box(ACCENT.darkened(0.4), 4, 6, 4))
	t.set_stylebox("panel", "TooltipPanel", box(PANEL_LIGHT, 4, 8, 6))
	t.set_stylebox("separator", "HSeparator", box(Color(1, 1, 1, 0.08), 0, 0, 1))
	t.set_constant("separation", "HSeparator", 12)
	return t


static func box(color: Color, radius := 6, pad_h := 0, pad_v := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.anti_aliasing = true
	return sb


static func label(text: String, size := 18, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func heading(text: String) -> Label:
	var l := label(text.to_upper(), 28)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 4)
	return l


static func button(text: String, min_width := 0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.x = min_width
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return b


static func difficulty_text(level: int) -> String:
	if level <= 0:
		return "Sandbox"
	return "●".repeat(level) + "○".repeat(5 - level)
