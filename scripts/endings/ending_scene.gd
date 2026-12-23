extends Control

## Shared ending presentation: title, subtitle, the full epilogue and a slow
## reveal. The ending itself was already decided by accumulated choices; this
## scene only reports it.

@export var ending_id: String = "LENNY"

var _body: RichTextLabel
var _title: Label
var _subtitle: Label
var _meta: Label
var _paragraphs: Array[String] = []
var _revealed: float = 0.0
var _total_chars: int = 0
var _done: bool = false
var _buttons: HBoxContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_build()
	_load_ending()


func _build() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Color(0.016, 0.018, 0.02, 1.0)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var glow: ColorRect = ColorRect.new()
	glow.color = Color(0.24, 0.09, 0.07, 0.16)
	add_child(glow)
	glow.anchor_left = 0.12
	glow.anchor_right = 0.88
	glow.anchor_top = 0.0
	glow.anchor_bottom = 0.0
	glow.offset_bottom = 240.0

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	column.anchor_left = 0.16
	column.anchor_right = 0.84
	column.anchor_top = 0.09
	column.anchor_bottom = 0.91

	_title = UITheme.make_title("ENDING", 54)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_subtitle = UITheme.make_label("", 16, UITheme.ACCENT_BRIGHT)
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_subtitle)
	var rule: ColorRect = ColorRect.new()
	rule.color = Color(0.3, 0.18, 0.16, 0.7)
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	column.add_child(rule)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.scroll_active = false
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_font_size_override("normal_font_size", 17)
	_body.add_theme_color_override("default_color", UITheme.TEXT)
	_body.add_theme_constant_override("line_separation", 7)
	scroll.add_child(_body)
	_meta = UITheme.make_label("", 12, UITheme.TEXT_DIM)
	_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_meta)
	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 12)
	column.add_child(_buttons)
	var reveal_button: Button = UITheme.make_button("Reveal All", 170.0)
	reveal_button.pressed.connect(_finish_reveal)
	_buttons.add_child(reveal_button)
	var menu_button: Button = UITheme.make_button("Return to Menu", 190.0)
	menu_button.pressed.connect(_on_return)
	_buttons.add_child(menu_button)
	var quit_button: Button = UITheme.make_button("Quit", 120.0)
	quit_button.pressed.connect(_on_quit)
	_buttons.add_child(quit_button)


func _load_ending() -> void:
	var ending: Dictionary = EndingManager.get_ending(ending_id)
	_title.text = str(ending.get("title", ending_id)).to_upper()
	_subtitle.text = str(ending.get("subtitle", ""))
	var raw_paragraphs: Array = ending.get("paragraphs", []) as Array
	for paragraph: Variant in raw_paragraphs:
		_paragraphs.append(str(paragraph))
	var combined: String = ""
	for paragraph: String in _paragraphs:
		combined += paragraph + "\n\n"
	_body.text = combined
	_total_chars = combined.length()
	_body.visible_characters = 0
	_meta.text = (
		"EVIDENCE RECOVERED %d%%   /   PITTY INFLUENCE %d   /   %s"
		% [
			int(round(DocumentDB.get_evidence_ratio() * 100.0)),
			int(round(PittyCore.influence)),
			PittyCore.get_tier(),
		]
	)
	AudioDirector.set_music_state("finale", 1.0)
	AudioDirector.set_ambience("silence", 1.5)


func _process(delta: float) -> void:
	if _done:
		return
	_revealed += delta * 46.0
	_body.visible_characters = int(_revealed)
	if _revealed >= float(_total_chars):
		_finish_reveal()


func _finish_reveal() -> void:
	_done = true
	_body.visible_characters = -1


func _on_return() -> void:
	ChapterDirector.return_to_main_menu()


func _on_quit() -> void:
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("skip_cinematic"):
		_finish_reveal()
		get_viewport().set_input_as_handled()
