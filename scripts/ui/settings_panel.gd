class_name SettingsPanel
extends Control

## Graphics, audio and control settings bound directly to SettingsManager. Every
## change applies immediately so the 45-60 FPS target can be tuned in place.

signal closed

var _quality: OptionButton
var _master: HSlider
var _music: HSlider
var _ambience: HSlider
var _sfx: HSlider
var _voice: HSlider
var _sensitivity: HSlider
var _shake: HSlider
var _brightness: HSlider
var _invert: CheckBox
var _subtitles: CheckBox
var _detection: CheckBox
var _vsync: CheckBox
var _fullscreen: CheckBox


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	_sync_from_settings()
	hide()


func _build() -> void:
	UITheme.dim_background(self)
	var panel: PanelContainer = UITheme.make_panel(0.97)
	add_child(panel)
	panel.anchor_left = 0.2
	panel.anchor_right = 0.8
	panel.anchor_top = 0.07
	panel.anchor_bottom = 0.93
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	panel.add_child(layout)
	var header: HBoxContainer = HBoxContainer.new()
	layout.add_child(header)
	var title: Label = UITheme.make_title("Settings", 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back: Button = UITheme.make_button("Back", 120.0)
	back.pressed.connect(close_panel)
	header.add_child(back)
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 22)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(columns)
	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	columns.add_child(left)
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	columns.add_child(right)

	left.add_child(UITheme.make_label("GRAPHICS", 14, UITheme.ACCENT_BRIGHT))
	_quality = OptionButton.new()
	_quality.add_item("LOW")
	_quality.add_item("MEDIUM")
	_quality.add_item("HIGH")
	_quality.add_item("ULTRA")
	_quality.item_selected.connect(_on_quality_changed)
	left.add_child(_quality)
	_brightness = _slider_row(left, "BRIGHTNESS", 0.6, 1.6, 0.04, _on_brightness_changed)
	left.add_child(UITheme.make_spacer(6.0))
	left.add_child(UITheme.make_label("AUDIO", 14, UITheme.ACCENT_BRIGHT))
	_master = _slider_row(left, "MASTER", 0.0, 1.0, 0.02, _on_master_changed)
	_music = _slider_row(left, "MUSIC", 0.0, 1.0, 0.02, _on_music_changed)
	_ambience = _slider_row(left, "AMBIENCE", 0.0, 1.0, 0.02, _on_ambience_changed)
	_sfx = _slider_row(left, "SFX", 0.0, 1.0, 0.02, _on_sfx_changed)
	_voice = _slider_row(left, "VOICE", 0.0, 1.0, 0.02, _on_voice_changed)

	right.add_child(UITheme.make_label("CONTROLS", 14, UITheme.ACCENT_BRIGHT))
	_sensitivity = _slider_row(
		right, "MOUSE SENSITIVITY", 0.0006, 0.006, 0.0001, _on_sensitivity_changed
	)
	_shake = _slider_row(right, "CAMERA SHAKE", 0.0, 1.0, 0.05, _on_shake_changed)
	_invert = _check_row(right, "INVERT LOOK", _on_invert_changed)
	_subtitles = _check_row(right, "SUBTITLES", _on_subtitles_changed)
	_detection = _check_row(right, "DETECTION METER", _on_detection_changed)
	right.add_child(UITheme.make_spacer(6.0))
	right.add_child(UITheme.make_label("DISPLAY", 14, UITheme.ACCENT_BRIGHT))
	_vsync = _check_row(right, "VERTICAL SYNC", _on_vsync_changed)
	_fullscreen = _check_row(right, "FULLSCREEN", _on_fullscreen_changed)
	right.add_child(UITheme.make_spacer(8.0))
	var note: Label = UITheme.make_label(
		"Target hardware: i3-9100F / GTX 1650 4 GB. HIGH is the intended preset at 1080p.",
		12,
		UITheme.TEXT_DIM,
		true
	)
	right.add_child(note)
	var footer: HBoxContainer = HBoxContainer.new()
	layout.add_child(footer)
	var apply: Button = UITheme.make_button("Apply & Save", 180.0)
	apply.pressed.connect(_apply_and_close)
	footer.add_child(apply)


func _slider_row(
	parent: VBoxContainer,
	text: String,
	min_value: float,
	max_value: float,
	step: float,
	callback: Callable
) -> HSlider:
	var row: VBoxContainer = VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	parent.add_child(row)
	var label: Label = UITheme.make_label(text, 12, UITheme.TEXT_DIM)
	row.add_child(label)
	var slider: HSlider = HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.custom_minimum_size = Vector2(0.0, 18.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(callback)
	row.add_child(slider)
	return slider


func _check_row(parent: VBoxContainer, text: String, callback: Callable) -> CheckBox:
	var check: CheckBox = CheckBox.new()
	check.text = text
	check.add_theme_font_size_override("font_size", 13)
	check.add_theme_color_override("font_color", UITheme.TEXT)
	check.toggled.connect(callback)
	parent.add_child(check)
	return check


func _sync_from_settings() -> void:
	_quality.selected = SettingsManager.graphics_quality
	_brightness.value = SettingsManager.brightness
	_master.value = SettingsManager.master_volume
	_music.value = SettingsManager.music_volume
	_ambience.value = SettingsManager.ambience_volume
	_sfx.value = SettingsManager.sfx_volume
	_voice.value = SettingsManager.voice_volume
	_sensitivity.value = SettingsManager.mouse_sensitivity
	_shake.value = SettingsManager.camera_shake
	_invert.button_pressed = SettingsManager.invert_y
	_subtitles.button_pressed = SettingsManager.subtitles_enabled
	_detection.button_pressed = SettingsManager.detection_meter_enabled
	_vsync.button_pressed = SettingsManager.vsync_enabled
	_fullscreen.button_pressed = SettingsManager.window_mode == 1


func open_panel() -> void:
	_sync_from_settings()
	show()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_panel() -> void:
	if not visible:
		return
	SettingsManager.save_settings()
	hide()
	closed.emit()


func _apply_and_close() -> void:
	SettingsManager.apply_all()
	close_panel()


func _on_quality_changed(index: int) -> void:
	SettingsManager.set_quality(index)


func _on_brightness_changed(value: float) -> void:
	SettingsManager.brightness = value
	SettingsManager.apply_all()


func _on_master_changed(value: float) -> void:
	SettingsManager.set_volume("master", value)


func _on_music_changed(value: float) -> void:
	SettingsManager.set_volume("music", value)


func _on_ambience_changed(value: float) -> void:
	SettingsManager.set_volume("ambience", value)


func _on_sfx_changed(value: float) -> void:
	SettingsManager.set_volume("sfx", value)


func _on_voice_changed(value: float) -> void:
	SettingsManager.set_volume("voice", value)


func _on_sensitivity_changed(value: float) -> void:
	SettingsManager.mouse_sensitivity = value


func _on_shake_changed(value: float) -> void:
	SettingsManager.camera_shake = value


func _on_invert_changed(value: bool) -> void:
	SettingsManager.invert_y = value


func _on_subtitles_changed(value: bool) -> void:
	SettingsManager.subtitles_enabled = value


func _on_detection_changed(value: bool) -> void:
	SettingsManager.detection_meter_enabled = value


func _on_vsync_changed(value: bool) -> void:
	SettingsManager.vsync_enabled = value
	SettingsManager.apply_all()


func _on_fullscreen_changed(value: bool) -> void:
	SettingsManager.window_mode = 1 if value else 0
	SettingsManager.apply_all()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		close_panel()
		get_viewport().set_input_as_handled()
