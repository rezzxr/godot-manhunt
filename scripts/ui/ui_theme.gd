class_name UITheme
extends RefCounted

## Shared visual language for every menu, overlay and HUD panel: cold concrete,
## faded paper text and a single rust-red accent. No external font dependency.

const TEXT: Color = Color(0.83, 0.82, 0.76, 1.0)
const TEXT_DIM: Color = Color(0.58, 0.58, 0.54, 1.0)
const ACCENT: Color = Color(0.66, 0.18, 0.16, 1.0)
const ACCENT_BRIGHT: Color = Color(0.84, 0.32, 0.24, 1.0)
const PITTY: Color = Color(0.76, 0.36, 0.34, 1.0)
const LENNY: Color = Color(0.78, 0.80, 0.74, 1.0)
const NURSE: Color = Color(0.62, 0.74, 0.70, 1.0)
const SUCCESS: Color = Color(0.46, 0.68, 0.5, 1.0)
const WARNING: Color = Color(0.82, 0.66, 0.32, 1.0)
const BACKDROP: Color = Color(0.028, 0.032, 0.036, 0.94)
const PANEL: Color = Color(0.055, 0.062, 0.068, 0.93)


static func panel_box(
	alpha: float = 0.93, border: Color = Color(0.22, 0.23, 0.24, 1.0)
) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(PANEL.r, PANEL.g, PANEL.b, alpha)
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 14.0
	return style


static func make_panel(alpha: float = 0.93) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", panel_box(alpha))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	return panel


static func make_label(
	text: String, size: int = 16, color: Color = TEXT, wrap: bool = false
) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


static func make_title(text: String, size: int = 26) -> Label:
	var label: Label = make_label(text.to_upper(), size, TEXT)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	return label


static func make_button(text: String, min_width: float = 0.0) -> Button:
	var button: Button = Button.new()
	button.text = text.to_upper()
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.9, 1.0))
	button.add_theme_color_override("font_pressed_color", ACCENT_BRIGHT)
	button.add_theme_color_override("font_disabled_color", Color(0.38, 0.38, 0.36, 1.0))
	button.add_theme_stylebox_override(
		"normal", _button_style(Color(0.08, 0.085, 0.09, 0.95), Color(0.2, 0.21, 0.22, 1.0))
	)
	button.add_theme_stylebox_override(
		"hover", _button_style(Color(0.13, 0.1, 0.095, 0.98), ACCENT)
	)
	button.add_theme_stylebox_override(
		"pressed", _button_style(Color(0.18, 0.09, 0.08, 0.98), ACCENT_BRIGHT)
	)
	button.add_theme_stylebox_override(
		"focus", _button_style(Color(0.12, 0.1, 0.095, 0.98), ACCENT_BRIGHT)
	)
	button.add_theme_stylebox_override(
		"disabled", _button_style(Color(0.06, 0.06, 0.065, 0.9), Color(0.16, 0.16, 0.16, 1.0))
	)
	if min_width > 0.0:
		button.custom_minimum_size = Vector2(min_width, 40.0)
	else:
		button.custom_minimum_size = Vector2(0.0, 38.0)
	return button


static func _button_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(1)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


static func make_bar(fill: Color, height: float = 10.0) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0.0, height)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_theme_stylebox_override("background", bar_background())
	bar.add_theme_stylebox_override("fill", bar_fill(fill))
	return bar


static func bar_background() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.032, 0.034, 0.9)
	style.border_color = Color(0.16, 0.17, 0.18, 1.0)
	style.set_border_width_all(1)
	return style


static func bar_fill(color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	return style


static func make_spacer(height: float) -> Control:
	var spacer: Control = Control.new()
	spacer.custom_minimum_size = Vector2(0.0, height)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer


static func speaker_color(speaker: String) -> Color:
	match speaker.to_upper():
		"PITTY":
			return PITTY
		"LENNY":
			return LENNY
		"DR. CHEN", "CHEN":
			return NURSE
		"DR. RIZOR", "RIZOR":
			return Color(0.82, 0.74, 0.52, 1.0)
		_:
			return TEXT_DIM


static func dim_background(parent: Control) -> ColorRect:
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.01, 0.012, 0.014, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return dim
