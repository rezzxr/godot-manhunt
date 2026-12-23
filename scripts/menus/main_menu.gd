extends Control

## Main menu: new game (with difficulty), continue, load, settings, quit. The
## backdrop is a procedural storm gradient rather than a static image, so it
## ships without external art dependencies.

var _new_game_button: Button
var _continue_button: Button
var _load_button: Button
var _difficulty: OptionButton
var _settings: SettingsPanel
var _slots: SaveSlotsPanel
var _status: Label
var _scanline: ColorRect
var _time: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_build()
	AudioDirector.set_music_state("menu", 1.0)
	AudioDirector.set_ambience("silence", 0.5)
	AudioDirector.enable_thunder(false)
	if GameHUD != null and GameHUD.has_method("prepare_menu"):
		GameHUD.call("prepare_menu")


func _process(delta: float) -> void:
	_time += delta
	if _scanline != null:
		_scanline.color = Color(0.5, 0.62, 0.6, 0.02 + 0.012 * sin(_time * 1.7))


func _build() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Color(0.023, 0.027, 0.03, 1.0)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(0.06, 0.075, 0.085, 1.0))
	gradient.set_color(1, Color(0.012, 0.014, 0.016, 1.0))
	var gradient_texture: GradientTexture2D = GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.fill_from = Vector2(0.5, 0.0)
	gradient_texture.fill_to = Vector2(0.5, 1.0)
	gradient_texture.width = 64
	gradient_texture.height = 512
	var sky: TextureRect = TextureRect.new()
	sky.texture = gradient_texture
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var roof: ColorRect = ColorRect.new()
	roof.color = Color(0.008, 0.01, 0.012, 1.0)
	roof.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(roof)
	roof.anchor_left = 0.0
	roof.anchor_right = 1.0
	roof.anchor_top = 0.0
	roof.anchor_bottom = 0.13

	var window_glow: ColorRect = ColorRect.new()
	window_glow.color = Color(0.35, 0.13, 0.09, 0.16)
	window_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(window_glow)
	_place(window_glow, 0.62, 0.5, 0.0, -110.0, 420.0, 220.0)

	_scanline = ColorRect.new()
	_scanline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scanline)
	_scanline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var frame_left: ColorRect = ColorRect.new()
	frame_left.color = Color(0.16, 0.17, 0.18, 0.55)
	frame_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame_left)
	_place(frame_left, 0.0, 0.0, 44.0, 0.0, 2.0, 1080.0)
	var frame_right: ColorRect = frame_left.duplicate() as ColorRect
	add_child(frame_right)
	frame_right.anchor_left = 1.0
	frame_right.anchor_right = 1.0
	frame_right.offset_left = -46.0
	frame_right.offset_right = -44.0

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	column.anchor_left = 0.07
	column.anchor_right = 0.07
	column.anchor_top = 0.12
	column.anchor_bottom = 0.12
	column.offset_left = 0.0
	column.offset_right = 520.0
	column.offset_top = 0.0
	column.offset_bottom = 720.0

	var studio: Label = UITheme.make_label("A MERCER COUNTY RECORD", 12, UITheme.TEXT_DIM)
	column.add_child(studio)
	var title: Label = UITheme.make_label("MERCER\nSYNDROME", 74, UITheme.TEXT)
	title.add_theme_color_override("font_shadow_color", Color(0.35, 0.05, 0.04, 0.7))
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 3)
	column.add_child(title)
	var subtitle: Label = UITheme.make_label(
		"ST. JUDE ASYLUM  /  MERCER CITY  /  OCTOBER 2006", 14, UITheme.ACCENT_BRIGHT
	)
	column.add_child(subtitle)
	column.add_child(UITheme.make_spacer(18.0))
	_difficulty = OptionButton.new()
	_difficulty.add_item("DIFFICULTY: ASSISTED")
	_difficulty.add_item("DIFFICULTY: STANDARD")
	_difficulty.add_item("DIFFICULTY: SEVERE")
	_difficulty.selected = 1
	_difficulty.custom_minimum_size = Vector2(330.0, 40.0)
	column.add_child(_difficulty)
	_new_game_button = UITheme.make_button("New Game", 330.0)
	_new_game_button.pressed.connect(_on_new_game)
	column.add_child(_new_game_button)
	_continue_button = UITheme.make_button("Continue", 330.0)
	_continue_button.pressed.connect(_on_continue)
	column.add_child(_continue_button)
	_load_button = UITheme.make_button("Load Game", 330.0)
	_load_button.pressed.connect(_on_load)
	column.add_child(_load_button)
	var chapters_button: Button = UITheme.make_button("Chapter Select", 330.0)
	chapters_button.pressed.connect(_on_chapters)
	column.add_child(chapters_button)
	var settings_button: Button = UITheme.make_button("Settings", 330.0)
	settings_button.pressed.connect(_on_settings)
	column.add_child(settings_button)
	var credits_button: Button = UITheme.make_button("Credits", 330.0)
	credits_button.pressed.connect(_on_credits)
	column.add_child(credits_button)
	var quit_button: Button = UITheme.make_button("Quit", 330.0)
	quit_button.pressed.connect(_on_quit)
	column.add_child(quit_button)
	column.add_child(UITheme.make_spacer(12.0))
	_status = UITheme.make_label("", 12, UITheme.TEXT_DIM, true)
	column.add_child(_status)

	var footer: Label = UITheme.make_label(
		(
			"Fictional work. St. Jude Asylum, the Ost Arcues archive and the ViJuda\n"
			+ "programme are invented. Contains depictions of institutional abuse\n"
			+ "and non-graphic violence. Godot 4.7.2 build."
		),
		11,
		Color(0.42, 0.43, 0.41, 1.0),
		true
	)
	add_child(footer)
	footer.anchor_left = 0.07
	footer.anchor_right = 0.93
	footer.anchor_top = 0.9
	footer.anchor_bottom = 0.9
	footer.offset_top = 0.0
	footer.offset_bottom = 60.0

	_settings = SettingsPanel.new()
	add_child(_settings)
	_slots = SaveSlotsPanel.new()
	add_child(_slots)
	_slots.slot_loaded.connect(_on_slot_loaded)
	var has_any: bool = SaveManager.has_saves()
	_continue_button.disabled = not has_any
	_load_button.disabled = not has_any
	_status.text = (
		"No checkpoint found. Start a new game."
		if not has_any
		else "Continue reads the most recent checkpoint."
	)


func _place(
	control: Control, ax: float, ay: float, ox: float, oy: float, width: float, height: float
) -> void:
	control.anchor_left = ax
	control.anchor_right = ax
	control.anchor_top = ay
	control.anchor_bottom = ay
	control.offset_left = ox
	control.offset_right = ox + width
	control.offset_top = oy
	control.offset_bottom = oy + height


func _on_new_game() -> void:
	AudioDirector.play_ui("confirm")
	var difficulty_index: int = clampi(_difficulty.selected, 0, 2)
	ChapterDirector.start_new_game(difficulty_index)


func _on_continue() -> void:
	if not ChapterDirector.continue_game():
		_status.text = "No checkpoint could be read."


func _on_load() -> void:
	_slots.open_panel("load")


func _on_chapters() -> void:
	AudioDirector.play_ui("confirm")
	SceneRouter.change_scene("res://scenes/menus/chapter_select.tscn", "", "")


func _on_credits() -> void:
	AudioDirector.play_ui("confirm")
	SceneRouter.change_scene("res://scenes/menus/credits.tscn", "", "")


func _on_settings() -> void:
	_settings.open_panel()


func _on_slot_loaded(_slot: int) -> void:
	_slots.close_panel()


func _on_quit() -> void:
	get_tree().quit()
