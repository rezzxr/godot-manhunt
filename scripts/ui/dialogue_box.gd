class_name DialogueBox
extends Control

## In-game conversation overlay. Reads DialogueRunner signals, shows speaker,
## body text and up to four choices. Advances with E / Space / Enter or click.

signal closed

var _panel: PanelContainer
var _speaker_label: Label
var _body_label: Label
var _choices_box: VBoxContainer
var _hint: Label
var _choice_count: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	hide()
	DialogueRunner.line_shown.connect(_on_line)
	DialogueRunner.choices_shown.connect(_on_choices)
	DialogueRunner.dialogue_ended.connect(_on_ended)
	EventBus.dialogue_finished.connect(_on_finished)


func _build() -> void:
	_panel = UITheme.make_panel(0.96)
	add_child(_panel)
	_panel.anchor_left = 0.14
	_panel.anchor_right = 0.86
	_panel.anchor_top = 0.62
	_panel.anchor_bottom = 0.94
	_panel.offset_left = 0.0
	_panel.offset_right = 0.0
	_panel.offset_top = 0.0
	_panel.offset_bottom = 0.0
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	_panel.add_child(layout)
	_speaker_label = UITheme.make_label("", 18, UITheme.TEXT_DIM)
	layout.add_child(_speaker_label)
	_body_label = UITheme.make_label("", 18, UITheme.TEXT, true)
	_body_label.custom_minimum_size = Vector2(0.0, 84.0)
	_body_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	layout.add_child(_body_label)
	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 6)
	layout.add_child(_choices_box)
	_hint = UITheme.make_label("[E] continue", 13, UITheme.TEXT_DIM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layout.add_child(_hint)


func _on_line(line: Dictionary) -> void:
	show()
	_speaker_label.text = str(line.get("speaker", "")).to_upper()
	_speaker_label.add_theme_color_override(
		"font_color", UITheme.speaker_color(_speaker_label.text)
	)
	_body_label.text = str(line.get("text", ""))
	_clear_choices()
	_hint.text = "[E] continue"
	_expose()


func _on_choices(choices: Array) -> void:
	show()
	_clear_choices()
	_choice_count = mini(choices.size(), 4)
	for index: int in _choice_count:
		var choice: Dictionary = choices[index] as Dictionary
		var button: Button = UITheme.make_button(
			"%d. %s" % [index + 1, str(choice.get("text", ""))]
		)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_choose.bind(index))
		_choices_box.add_child(button)
	_hint.text = "Choose 1-%d" % _choice_count
	_expose()


func _choose(index: int) -> void:
	if not DialogueRunner.is_active():
		return
	_clear_choices()
	_hint.text = "[E] continue"
	DialogueRunner.choose(index)


func _clear_choices() -> void:
	for child: Node in _choices_box.get_children():
		child.queue_free()
	_choice_count = 0


func advance() -> void:
	if not visible or not DialogueRunner.is_active():
		return
	if _choice_count > 0:
		return
	DialogueRunner.advance()


func choose_by_number(index: int) -> void:
	if _choice_count <= 0 or index < 0 or index >= _choice_count:
		return
	_choose(index)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not DialogueRunner.is_active():
		return
	if (
		event is InputEventKey
		and (event as InputEventKey).pressed
		and not (event as InputEventKey).echo
	):
		var key_event: InputEventKey = event as InputEventKey
		if key_event.physical_keycode == KEY_1:
			choose_by_number(0)
			get_viewport().set_input_as_handled()
		elif key_event.physical_keycode == KEY_2:
			choose_by_number(1)
			get_viewport().set_input_as_handled()
		elif key_event.physical_keycode == KEY_3:
			choose_by_number(2)
			get_viewport().set_input_as_handled()
		elif key_event.physical_keycode == KEY_4:
			choose_by_number(3)
			get_viewport().set_input_as_handled()
		elif key_event.physical_keycode in [KEY_E, KEY_SPACE, KEY_ENTER]:
			if event.is_action_pressed("interact") or event.is_action_pressed("skip_cinematic"):
				advance()
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if (
			mouse_event.pressed
			and mouse_event.button_index == MOUSE_BUTTON_LEFT
			and _choice_count == 0
		):
			advance()
			get_viewport().set_input_as_handled()


func _expose() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	AudioDirector.duck_music(true)


func _on_ended(_dialogue_id: String) -> void:
	hide()


func _on_finished(_dialogue_id: String) -> void:
	hide()
	closed.emit()
	AudioDirector.duck_music(false)
	if is_inside_tree():
		var hud: Node = get_tree().root.get_node_or_null("GameHUD")
		if hud != null and hud.has_method("on_dialogue_ui_closed"):
			hud.call_deferred("on_dialogue_ui_closed")
