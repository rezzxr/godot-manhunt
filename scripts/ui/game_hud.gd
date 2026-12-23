extends CanvasLayer

## Autoloaded gameplay HUD and overlay host. Owns the objective/stealth/condition
## readouts, interaction prompt, subtitles, toasts, the document reader, archive
## list, carry inventory, pause menu, save slots and settings. The world pauses
## while any modal overlay is open.

var _root: Control
var _objectives_panel: PanelContainer
var _objective_headline: Label
var _objective_list: VBoxContainer
var _stealth_panel: PanelContainer
var _exposure_label: Label
var _threat_label: Label
var _detection_bar: ProgressBar
var _pitty_label: Label
var _condition_panel: PanelContainer
var _health_bar: ProgressBar
var _stamina_bar: ProgressBar
var _panic_bar: ProgressBar
var _battery_label: Label
var _interaction_panel: PanelContainer
var _interaction_label: Label
var _subtitle_panel: PanelContainer
var _subtitle_speaker: Label
var _subtitle_text: Label
var _toast_label: Label
var _crosshair: ColorRect
var _flash_overlay: ColorRect
var _pitty_overlay: ColorRect
var _death_overlay: Control
var _chapter_banner: PanelContainer
var _vhs_layer: CanvasLayer
var _chapter_title: Label
var _chapter_subtitle: Label

var _dialogue_box: DialogueBox
var _reader: DocumentReader
var _inventory: InventoryPanel
var _settings: SettingsPanel
var _slots: SaveSlotsPanel
var _pause: PauseMenu
var _archive_overlay: Control
var _archive_list: VBoxContainer
var _objectives_overlay: Control
var _objectives_log_list: VBoxContainer

var _pause_reasons: Dictionary = {}
var _player: PlayerController = null
var _gameplay: bool = false
var _scan_timer: float = 0.0
var _subtitle_time: float = 0.0
var _toast_time: float = 0.0
var _toast_queue: Array[String] = []
var _flash_time: float = 0.0
var _pitty_flash: float = 0.0
var _chapter_time: float = 0.0
var _hint_shown: bool = false


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_vhs()
	_build_hud()
	_build_overlays()
	_connect_signals()
	visible = false


func _build_vhs() -> void:
	var shader: Shader = load("res://resources/shaders/vhs_atmosphere.gdshader") as Shader
	if shader == null:
		return
	_vhs_layer = CanvasLayer.new()
	_vhs_layer.name = "VHS"
	_vhs_layer.layer = 5
	add_child(_vhs_layer)
	var copy: BackBufferCopy = BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_vhs_layer.add_child(copy)
	var overlay: ColorRect = ColorRect.new()
	overlay.name = "VHSOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("grain_strength", 0.014)
	material.set_shader_parameter("vignette_strength", 0.28)
	material.set_shader_parameter("chromatic_amount", 0.0010)
	material.set_shader_parameter("scanline_strength", 0.010)
	overlay.material = material
	_vhs_layer.add_child(overlay)
	_vhs_layer.visible = false


func _build_hud() -> void:
	_root = Control.new()
	_root.name = "HUDRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_flash_overlay = ColorRect.new()
	_flash_overlay.color = Color(0.42, 0.03, 0.02, 0.0)
	_flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash_overlay)
	_flash_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_pitty_overlay = ColorRect.new()
	_pitty_overlay.color = Color(0.16, 0.03, 0.05, 0.0)
	_pitty_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_pitty_overlay)
	_pitty_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_crosshair = ColorRect.new()
	_crosshair.color = Color(0.85, 0.85, 0.8, 0.42)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.custom_minimum_size = Vector2(4.0, 4.0)
	_root.add_child(_crosshair)
	_place(_crosshair, 0.5, 0.5, -2.0, -2.0, 4.0, 4.0)

	_objectives_panel = UITheme.make_panel(0.72)
	_root.add_child(_objectives_panel)
	_place(_objectives_panel, 0.0, 0.0, 24.0, 22.0, 380.0, 168.0)
	var objective_layout: VBoxContainer = VBoxContainer.new()
	objective_layout.add_theme_constant_override("separation", 4)
	_objectives_panel.add_child(objective_layout)
	objective_layout.add_child(UITheme.make_label("OBJECTIVE", 11, UITheme.ACCENT_BRIGHT))
	_objective_headline = UITheme.make_label("", 18, UITheme.TEXT, true)
	objective_layout.add_child(_objective_headline)
	_objective_list = VBoxContainer.new()
	_objective_list.add_theme_constant_override("separation", 2)
	objective_layout.add_child(_objective_list)

	_stealth_panel = UITheme.make_panel(0.72)
	_root.add_child(_stealth_panel)
	_place(_stealth_panel, 1.0, 0.0, -294.0, 22.0, 270.0, 132.0)
	var stealth_layout: VBoxContainer = VBoxContainer.new()
	stealth_layout.add_theme_constant_override("separation", 4)
	_stealth_panel.add_child(stealth_layout)
	stealth_layout.add_child(UITheme.make_label("EXPOSURE", 11, UITheme.ACCENT_BRIGHT))
	var stealth_row: HBoxContainer = HBoxContainer.new()
	stealth_layout.add_child(stealth_row)
	_exposure_label = UITheme.make_label("SHADOW", 17, UITheme.TEXT)
	_exposure_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stealth_row.add_child(_exposure_label)
	_threat_label = UITheme.make_label("CALM", 13, UITheme.TEXT_DIM)
	stealth_row.add_child(_threat_label)
	_detection_bar = UITheme.make_bar(UITheme.ACCENT_BRIGHT, 8.0)
	_detection_bar.max_value = 100.0
	_detection_bar.value = 0.0
	stealth_layout.add_child(_detection_bar)
	_pitty_label = UITheme.make_label("PITTY  STABLE", 11, UITheme.PITTY)
	stealth_layout.add_child(_pitty_label)

	_condition_panel = UITheme.make_panel(0.72)
	_root.add_child(_condition_panel)
	_place(_condition_panel, 0.0, 1.0, 24.0, -150.0, 340.0, 128.0)
	var condition_layout: VBoxContainer = VBoxContainer.new()
	condition_layout.add_theme_constant_override("separation", 4)
	_condition_panel.add_child(condition_layout)
	condition_layout.add_child(UITheme.make_label("CONDITION", 11, UITheme.ACCENT_BRIGHT))
	var health_row: HBoxContainer = HBoxContainer.new()
	condition_layout.add_child(health_row)
	health_row.add_child(UITheme.make_label("BODY", 10, UITheme.TEXT_DIM))
	_health_bar = UITheme.make_bar(Color(0.62, 0.18, 0.16, 1.0), 9.0)
	_health_bar.max_value = 100.0
	health_row.add_child(_health_bar)
	var stamina_row: HBoxContainer = HBoxContainer.new()
	condition_layout.add_child(stamina_row)
	stamina_row.add_child(UITheme.make_label("BREATH", 10, UITheme.TEXT_DIM))
	_stamina_bar = UITheme.make_bar(Color(0.38, 0.55, 0.42, 1.0), 9.0)
	_stamina_bar.max_value = 100.0
	stamina_row.add_child(_stamina_bar)
	var panic_row: HBoxContainer = HBoxContainer.new()
	condition_layout.add_child(panic_row)
	panic_row.add_child(UITheme.make_label("PANIC", 10, UITheme.TEXT_DIM))
	_panic_bar = UITheme.make_bar(Color(0.72, 0.56, 0.22, 1.0), 9.0)
	_panic_bar.max_value = 100.0
	panic_row.add_child(_panic_bar)
	_battery_label = UITheme.make_label("LIGHT 100%", 11, UITheme.TEXT_DIM)
	condition_layout.add_child(_battery_label)

	_interaction_panel = UITheme.make_panel(0.82)
	_root.add_child(_interaction_panel)
	_place(_interaction_panel, 0.5, 1.0, -310.0, -116.0, 620.0, 46.0)
	_interaction_label = UITheme.make_label("", 15, UITheme.TEXT)
	_interaction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interaction_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_interaction_panel.add_child(_interaction_label)
	_interaction_panel.visible = false

	_subtitle_panel = UITheme.make_panel(0.78)
	_root.add_child(_subtitle_panel)
	_place(_subtitle_panel, 0.5, 1.0, -450.0, -206.0, 900.0, 76.0)
	var subtitle_layout: VBoxContainer = VBoxContainer.new()
	subtitle_layout.add_theme_constant_override("separation", 2)
	_subtitle_panel.add_child(subtitle_layout)
	_subtitle_speaker = UITheme.make_label("", 13, UITheme.TEXT_DIM)
	subtitle_layout.add_child(_subtitle_speaker)
	_subtitle_text = UITheme.make_label("", 16, UITheme.TEXT, true)
	subtitle_layout.add_child(_subtitle_text)
	_subtitle_panel.visible = false

	_toast_label = UITheme.make_label("", 16, UITheme.TEXT)
	_toast_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	_toast_label.add_theme_constant_override("shadow_offset_x", 1)
	_toast_label.add_theme_constant_override("shadow_offset_y", 1)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_toast_label)
	_place(_toast_label, 0.5, 0.0, -400.0, 88.0, 800.0, 32.0)
	_toast_label.visible = false

	_chapter_banner = UITheme.make_panel(0.82)
	_root.add_child(_chapter_banner)
	_place(_chapter_banner, 0.5, 0.16, -330.0, 0.0, 660.0, 108.0)
	var banner_layout: VBoxContainer = VBoxContainer.new()
	banner_layout.add_theme_constant_override("separation", 2)
	_chapter_banner.add_child(banner_layout)
	_chapter_title = UITheme.make_title("", 26)
	_chapter_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_layout.add_child(_chapter_title)
	_chapter_subtitle = UITheme.make_label("", 13, UITheme.TEXT_DIM)
	_chapter_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_layout.add_child(_chapter_subtitle)
	_chapter_banner.visible = false

	_death_overlay = Control.new()
	_death_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_death_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_death_overlay)
	var death_dim: ColorRect = ColorRect.new()
	death_dim.color = Color(0.02, 0.015, 0.015, 0.86)
	death_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_death_overlay.add_child(death_dim)
	var death_label: Label = UITheme.make_title("You are down", 46)
	death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	death_label.add_theme_color_override("font_color", Color(0.72, 0.24, 0.2, 1.0))
	_death_overlay.add_child(death_label)
	death_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var death_hint: Label = UITheme.make_label(
		"Recovering last checkpoint...", 15, UITheme.TEXT_DIM
	)
	death_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_overlay.add_child(death_hint)
	_place(death_hint, 0.5, 0.58, -220.0, 0.0, 440.0, 30.0)
	_death_overlay.visible = false


func _build_overlays() -> void:
	_dialogue_box = DialogueBox.new()
	_root.add_child(_dialogue_box)
	_reader = DocumentReader.new()
	_root.add_child(_reader)
	_inventory = InventoryPanel.new()
	_root.add_child(_inventory)
	_settings = SettingsPanel.new()
	_root.add_child(_settings)
	_slots = SaveSlotsPanel.new()
	_root.add_child(_slots)
	_pause = PauseMenu.new()
	_root.add_child(_pause)
	_archive_overlay = _build_archive_overlay()
	_root.add_child(_archive_overlay)
	_objectives_overlay = _build_objectives_overlay()
	_root.add_child(_objectives_overlay)


func _build_archive_overlay() -> Control:
	var overlay: Control = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	UITheme.dim_background(overlay)
	var panel: PanelContainer = UITheme.make_panel(0.97)
	overlay.add_child(panel)
	panel.anchor_left = 0.22
	panel.anchor_right = 0.78
	panel.anchor_top = 0.12
	panel.anchor_bottom = 0.88
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	panel.add_child(layout)
	var header: HBoxContainer = HBoxContainer.new()
	layout.add_child(header)
	var title: Label = UITheme.make_title("Archive", 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button: Button = UITheme.make_button("Close [J]", 130.0)
	close_button.pressed.connect(_close_archive)
	header.add_child(close_button)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	_archive_list = VBoxContainer.new()
	_archive_list.add_theme_constant_override("separation", 5)
	_archive_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_archive_list)
	return overlay


func _build_objectives_overlay() -> Control:
	var overlay: Control = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	UITheme.dim_background(overlay)
	var panel: PanelContainer = UITheme.make_panel(0.97)
	overlay.add_child(panel)
	panel.anchor_left = 0.24
	panel.anchor_right = 0.76
	panel.anchor_top = 0.14
	panel.anchor_bottom = 0.86
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	panel.add_child(layout)
	var header: HBoxContainer = HBoxContainer.new()
	layout.add_child(header)
	var title: Label = UITheme.make_title("Objectives", 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button: Button = UITheme.make_button("Close [Tab]", 140.0)
	close_button.pressed.connect(_close_objectives_log)
	header.add_child(close_button)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	_objectives_log_list = VBoxContainer.new()
	_objectives_log_list.add_theme_constant_override("separation", 6)
	_objectives_log_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_objectives_log_list)
	return overlay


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


func _connect_signals() -> void:
	EventBus.interaction_focus_changed.connect(_on_interaction_focus)
	EventBus.objective_added.connect(_on_objective_changed)
	EventBus.objective_progress.connect(_on_objective_progress)
	EventBus.objective_completed.connect(_on_objective_completed)
	EventBus.objective_failed.connect(_on_objective_failed)
	EventBus.subtitle_requested.connect(_on_subtitle)
	EventBus.toast_requested.connect(_on_toast)
	EventBus.detection_changed.connect(_on_detection_changed)
	EventBus.player_health_changed.connect(_on_health_changed)
	EventBus.player_stamina_changed.connect(_on_stamina_changed)
	EventBus.player_condition_changed.connect(_on_condition_changed)
	EventBus.player_died.connect(_on_player_died)
	EventBus.pitty_spoke.connect(_on_pitty_spoke)
	EventBus.personality_changed.connect(_on_personality_changed)
	EventBus.dialogue_started.connect(_on_dialogue_started)
	EventBus.screen_effect_requested.connect(_on_screen_effect)
	EventBus.level_ready.connect(_on_level_ready)
	EventBus.chapter_started.connect(_on_chapter_started)
	EventBus.document_found.connect(_on_document_found)
	DocumentDB.document_opened.connect(_on_document_opened)
	EventBus.alarm_changed.connect(_on_alarm_changed)
	SceneRouter.scene_changed.connect(_on_scene_changed)
	_reader.closed.connect(_on_reader_closed)
	_inventory.closed.connect(_on_inventory_closed)
	_settings.closed.connect(_on_settings_closed)
	_slots.closed.connect(_on_slots_closed)
	_slots.slot_loaded.connect(_on_slot_loaded)
	_pause.resume_requested.connect(_close_pause)
	_pause.save_requested.connect(_open_save_slots.bind("save"))
	_pause.load_requested.connect(_open_save_slots.bind("load"))
	_pause.settings_requested.connect(_open_settings)
	_pause.main_menu_requested.connect(_on_main_menu_requested)
	_pause.quit_requested.connect(_on_quit_requested)


func _process(delta: float) -> void:
	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 0.3
		_refresh_gameplay_state()
		_poll_player_state()
	if _subtitle_time > 0.0:
		_subtitle_time -= delta
		if _subtitle_time <= 0.0:
			_subtitle_panel.visible = false
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0:
			_toast_label.visible = false
			_show_next_toast()
	if _flash_time > 0.0:
		_flash_time = maxf(_flash_time - delta, 0.0)
		_flash_overlay.color = Color(0.42, 0.03, 0.02, _flash_time * 0.9)
	if _pitty_flash > 0.0:
		_pitty_flash = maxf(_pitty_flash - delta * 0.9, 0.0)
		_pitty_overlay.color = Color(0.16, 0.03, 0.05, _pitty_flash * 0.55)
	if _chapter_time > 0.0:
		_chapter_time -= delta
		if _chapter_time <= 0.0:
			_chapter_banner.visible = false


func _refresh_gameplay_state() -> void:
	var in_level: bool = get_tree().get_first_node_in_group("gameplay_level") != null
	if in_level != _gameplay:
		_gameplay = in_level
		visible = _gameplay
		if _vhs_layer != null:
			_vhs_layer.visible = _gameplay and SettingsManager.graphics_quality > 0
		if not _gameplay:
			_close_all_modals(false)
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		elif not _has_pause_reason():
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if _gameplay:
		var node: Node = get_tree().get_first_node_in_group("player")
		if node is PlayerController:
			_player = node as PlayerController


func _poll_player_state() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if _player.is_dead_state():
		return
	_health_bar.value = _player.condition.health
	_stamina_bar.value = _player.condition.stamina
	_panic_bar.value = _player.condition.panic
	_battery_label.text = "LIGHT %d%%" % int(round(_player.get_flashlight_charge()))
	if _player.stealth != null:
		_exposure_label.text = _player.stealth.get_exposure_label()
		_exposure_label.add_theme_color_override(
			"font_color", UITheme.SUCCESS if _player.stealth.visibility < 0.35 else UITheme.WARNING
		)
	if SettingsManager.detection_meter_enabled:
		_detection_bar.visible = true
		_threat_label.visible = true
		_detection_bar.value = StealthDirector.threat_value * 100.0
		_threat_label.text = StealthDirector.get_state_name()
	else:
		_detection_bar.visible = false
		_threat_label.visible = false
	_pitty_label.text = (
		"PITTY  %s  -  INFLUENCE %d" % [PittyCore.get_tier(), int(round(PittyCore.influence))]
	)


func _unhandled_input(event: InputEvent) -> void:
	if not _gameplay:
		return
	if _archive_overlay.visible:
		if event.is_action_pressed("documents") or event.is_action_pressed("pause"):
			_close_archive()
			get_viewport().set_input_as_handled()
		return
	if _objectives_overlay.visible:
		if event.is_action_pressed("objectives") or event.is_action_pressed("pause"):
			_close_objectives_log()
			get_viewport().set_input_as_handled()
		return
	if _any_modal_visible():
		return
	if DialogueRunner.is_active():
		return
	if event.is_action_pressed("pause"):
		_open_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory"):
		_open_inventory()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("documents"):
		_open_archive()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("objectives"):
		_open_objectives_log()
		get_viewport().set_input_as_handled()


func _any_modal_visible() -> bool:
	return (
		_reader.visible
		or _inventory.visible
		or _settings.visible
		or _slots.visible
		or _pause.visible
		or DialogueRunner.is_active()
	)


func _has_pause_reason() -> bool:
	return not _pause_reasons.is_empty()


func _set_pause_reason(key: String, active: bool) -> void:
	if active:
		_pause_reasons[key] = true
	else:
		_pause_reasons.erase(key)
	var should_pause: bool = not _pause_reasons.is_empty()
	if get_tree().paused != should_pause:
		get_tree().paused = should_pause
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if should_pause else Input.MOUSE_MODE_CAPTURED)


func _open_pause() -> void:
	_pause.open_menu()
	_set_pause_reason("pause", true)


func _close_pause() -> void:
	_pause.close_menu()
	_set_pause_reason("pause", false)


func _open_save_slots(mode: String) -> void:
	_slots.open_panel(mode)
	_set_pause_reason("slots", true)


func _on_slots_closed() -> void:
	_set_pause_reason("slots", false)


func _on_slot_loaded(_slot: int) -> void:
	_close_all_modals(true)


func _open_settings() -> void:
	_settings.open_panel()
	_set_pause_reason("settings", true)


func _on_settings_closed() -> void:
	_set_pause_reason("settings", false)


func _open_inventory() -> void:
	_inventory.open_panel()
	_set_pause_reason("inventory", true)


func _on_inventory_closed() -> void:
	_set_pause_reason("inventory", false)


func _on_reader_closed() -> void:
	_set_pause_reason("reader", false)


func _on_document_opened(_document_id: String) -> void:
	_close_archive()
	_set_pause_reason("reader", true)
	_set_pause_reason("archive", false)


func _open_archive() -> void:
	_close_archive_list()
	_archive_overlay.visible = true
	_set_pause_reason("archive", true)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _close_archive() -> void:
	if not _archive_overlay.visible:
		return
	_archive_overlay.visible = false
	_set_pause_reason("archive", false)


func _close_archive_list() -> void:
	for child: Node in _archive_list.get_children():
		child.queue_free()
	var documents: Array[String] = DocumentDB.get_found_ids()
	if documents.is_empty():
		_archive_list.add_child(
			UITheme.make_label("No documents recovered yet.", 15, UITheme.TEXT_DIM)
		)
		return
	for document_id: String in documents:
		var document: Dictionary = DocumentDB.get_document(document_id)
		var button: Button = (
			UITheme
			. make_button(
				(
					"CH.%d  %s  -  %s"
					% [
						int(document.get("chapter", 1)),
						str(document.get("title", document_id)),
						str(document.get("type", "record")).to_upper(),
					]
				)
			)
		)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_open_document_from_archive.bind(document_id))
		_archive_list.add_child(button)


func _open_document_from_archive(document_id: String) -> void:
	_archive_overlay.visible = false
	_set_pause_reason("archive", false)
	DocumentDB.open_document(document_id)


func _open_objectives_log() -> void:
	_refresh_objectives_log()
	_objectives_overlay.visible = true
	_set_pause_reason("objectives", true)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _close_objectives_log() -> void:
	if not _objectives_overlay.visible:
		return
	_objectives_overlay.visible = false
	_set_pause_reason("objectives", false)


func _refresh_objectives_log() -> void:
	for child: Node in _objectives_log_list.get_children():
		child.queue_free()
	var all: Array[Dictionary] = ObjectiveTracker.get_all_objectives()
	if all.is_empty():
		_objectives_log_list.add_child(
			UITheme.make_label("No objectives recorded.", 15, UITheme.TEXT_DIM)
		)
		return
	for objective: Dictionary in all:
		var status: int = int(objective.get("status", 0))
		var prefix: String = "[ ]"
		var color: Color = UITheme.TEXT
		if status == ObjectiveTracker.STATUS_COMPLETE:
			prefix = "[X]"
			color = UITheme.SUCCESS
		elif status == ObjectiveTracker.STATUS_FAILED:
			prefix = "[!]"
			color = UITheme.ACCENT_BRIGHT
		var title: Label = UITheme.make_label(
			"%s  %s" % [prefix, str(objective.get("title", ""))], 16, color
		)
		_objectives_log_list.add_child(title)
		var description: Label = UITheme.make_label(
			"      " + str(objective.get("description", "")), 13, UITheme.TEXT_DIM, true
		)
		_objectives_log_list.add_child(description)


func _close_all_modals(unpause: bool) -> void:
	_archive_overlay.visible = false
	_objectives_overlay.visible = false
	_reader.visible = false
	_inventory.visible = false
	_settings.visible = false
	_slots.visible = false
	_pause.close_menu()
	if DocumentDB.current_document_id != "":
		DocumentDB.close_document()
	_pause_reasons.clear()
	if unpause and get_tree().paused:
		get_tree().paused = false


func _on_main_menu_requested() -> void:
	_close_all_modals(true)
	ChapterDirector.return_to_main_menu()


func _on_quit_requested() -> void:
	_close_all_modals(true)
	get_tree().quit()


func _on_scene_changed(scene_path: String) -> void:
	if scene_path.contains("/menus/"):
		visible = false
		_gameplay = false
		if _vhs_layer != null:
			_vhs_layer.visible = false


func _on_level_ready(_level_id: String, _display_name: String) -> void:
	_death_overlay.visible = false
	_flash_time = 0.0
	_chapter_banner.visible = false
	_detection_bar.value = 0.0
	_threat_label.text = "CALM"
	_refresh_objectives()
	if not _hint_shown:
		_hint_shown = true
		var hint: String = "[WASD] move  [CTRL] crouch  [E] interact  [Q] takedown\n"
		hint += "[L] light  [J] archive  [TAB] objectives  [ESC] pause"
		_on_toast(hint)


func _on_chapter_started(chapter: int, title: String) -> void:
	var chapter_data: Dictionary = ChapterDirector.get_chapter_data(chapter)
	_chapter_title.text = "CHAPTER %d  -  %s" % [chapter, title.to_upper()]
	_chapter_subtitle.text = str(chapter_data.get("subtitle", ""))
	_chapter_banner.visible = true
	_chapter_time = 4.5


func _on_interaction_focus(prompt: String, available: bool) -> void:
	if prompt.is_empty() or not _gameplay:
		_interaction_panel.visible = false
		return
	_interaction_panel.visible = true
	_interaction_label.text = "[E]  %s" % prompt
	_interaction_label.add_theme_color_override(
		"font_color", UITheme.TEXT if available else UITheme.TEXT_DIM
	)


func _on_objective_changed(_objective_id: String) -> void:
	_refresh_objectives()
	if _objectives_overlay.visible:
		_refresh_objectives_log()


func _on_objective_progress(_objective_id: String, _current: int, _target: int) -> void:
	_refresh_objectives()


func _on_objective_completed(_objective_id: String) -> void:
	_refresh_objectives()
	_on_toast("Objective complete")
	PittyCore.request_comment("objective_complete")


func _on_objective_failed(_objective_id: String) -> void:
	_refresh_objectives()


func _refresh_objectives() -> void:
	for child: Node in _objective_list.get_children():
		child.queue_free()
	var active: Array[Dictionary] = ObjectiveTracker.get_active_objectives()
	_objective_headline.text = ObjectiveTracker.get_headline()
	if _objective_headline.text.is_empty():
		_objective_headline.text = "No active objective"
	var shown: int = 0
	for objective: Dictionary in active:
		if shown >= 3:
			break
		shown += 1
		var line: Label = UITheme.make_label(
			"- " + str(objective.get("title", "")), 13, UITheme.TEXT_DIM, true
		)
		_objective_list.add_child(line)


func _on_subtitle(speaker: String, text: String, duration: float) -> void:
	if not SettingsManager.subtitles_enabled or text.is_empty():
		return
	_subtitle_panel.visible = true
	_subtitle_speaker.text = speaker.to_upper()
	_subtitle_speaker.add_theme_color_override("font_color", UITheme.speaker_color(speaker))
	_subtitle_text.text = text
	_subtitle_time = maxf(duration, 1.5)


func _on_pitty_spoke(line: Dictionary) -> void:
	_pitty_flash = 0.6
	_on_subtitle("PITTY", str(line.get("text", "")), 4.6)


func _on_personality_changed(_balance: float, _influence: float) -> void:
	if _player != null and is_instance_valid(_player):
		_pitty_label.text = (
			"PITTY  %s  -  INFLUENCE %d" % [PittyCore.get_tier(), int(round(PittyCore.influence))]
		)


func _on_detection_changed(value: float, state: int) -> void:
	_detection_bar.value = clampf(value * 100.0, 0.0, 100.0)
	var label: String = "CALM"
	var color: Color = UITheme.SUCCESS
	match state:
		StealthDirector.STATE_SUSPICIOUS:
			label = "SUSPICIOUS"
			color = UITheme.WARNING
		StealthDirector.STATE_ALERT:
			label = "SPOTTED"
			color = UITheme.ACCENT_BRIGHT
		StealthDirector.STATE_ALARM:
			label = "ALARM"
			color = UITheme.ACCENT
		_:
			label = "CALM"
			color = UITheme.SUCCESS
	_threat_label.text = label
	_threat_label.add_theme_color_override("font_color", color)


func _on_alarm_changed(level: int) -> void:
	if level > 0:
		_on_toast("ALARM - security is sweeping the level")
		AudioDirector.set_tension(1.0)


func _on_health_changed(current: float, maximum: float) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current


func _on_stamina_changed(current: float, maximum: float) -> void:
	_stamina_bar.max_value = maximum
	_stamina_bar.value = current


func _on_condition_changed(snapshot: Dictionary) -> void:
	_panic_bar.value = float(snapshot.get("panic", 0.0))


func _on_player_died() -> void:
	_death_overlay.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_flash_time = 0.0


func _on_screen_effect(effect: String, strength: float) -> void:
	match effect:
		"damage", "blood":
			_flash_time = clampf(strength, 0.15, 1.0)
		"static":
			_pitty_flash = clampf(strength, 0.15, 1.0)
		_:
			pass


func prepare_menu() -> void:
	_close_all_modals(true)
	visible = false
	_gameplay = false
	if _vhs_layer != null:
		_vhs_layer.visible = false


func _on_dialogue_started(_dialogue_id: String) -> void:
	_set_pause_reason("dialogue", true)
	_interaction_panel.visible = false


func on_dialogue_ui_closed() -> void:
	_set_pause_reason("dialogue", false)


func _on_document_found(_document_id: String) -> void:
	if _archive_overlay.visible:
		_close_archive_list()
		_open_archive()


func _on_toast(message: String) -> void:
	if message.is_empty():
		return
	if _toast_time > 0.0:
		_toast_queue.append(message)
		return
	_toast_label.text = message
	_toast_label.visible = true
	_toast_time = 3.2


func _show_next_toast() -> void:
	if _toast_queue.is_empty():
		return
	var next_message: String = _toast_queue.pop_front()
	_toast_label.text = next_message
	_toast_label.visible = true
	_toast_time = 3.2
