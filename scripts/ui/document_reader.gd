class_name DocumentReader
extends Control

## Full-screen archive reader. Pages are rendered as paper on a dark desk; the
## text is the actual document body from data/documents.

signal closed

var _title_label: Label
var _meta_label: Label
var _body: RichTextLabel
var _footer: Label
var _current_id: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	hide()
	DocumentDB.document_opened.connect(_on_opened)
	DocumentDB.document_closed.connect(_on_document_closed)


func _build() -> void:
	UITheme.dim_background(self)
	var panel: PanelContainer = UITheme.make_panel(0.985)
	add_child(panel)
	panel.anchor_left = 0.18
	panel.anchor_right = 0.82
	panel.anchor_top = 0.08
	panel.anchor_bottom = 0.92
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	panel.add_child(layout)
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	layout.add_child(header)
	_title_label = UITheme.make_title("DOCUMENT", 24)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title_label)
	var close_button: Button = UITheme.make_button("Close [E]", 120.0)
	close_button.pressed.connect(close_reader)
	header.add_child(close_button)
	_meta_label = UITheme.make_label("", 13, UITheme.TEXT_DIM)
	layout.add_child(_meta_label)
	var rule: ColorRect = ColorRect.new()
	rule.color = Color(0.24, 0.23, 0.21, 1.0)
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	layout.add_child(rule)
	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = false
	_body.scroll_active = true
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_font_size_override("normal_font_size", 17)
	_body.add_theme_color_override("default_color", UITheme.TEXT)
	_body.add_theme_constant_override("line_separation", 6)
	layout.add_child(_body)
	_footer = UITheme.make_label("ARCHIVE COPY - MERCER COUNTY", 12, UITheme.TEXT_DIM)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layout.add_child(_footer)


func _on_opened(document_id: String) -> void:
	var document: Dictionary = DocumentDB.get_document(document_id)
	if document.is_empty():
		return
	_current_id = document_id
	_title_label.text = str(document.get("title", "UNTITLED"))
	_meta_label.text = (
		"%s  /  %s  /  %s  /  %s"
		% [
			str(document.get("type", "record")).to_upper(),
			str(document.get("author", "UNKNOWN")),
			str(document.get("date", "")),
			str(document.get("location", "")),
		]
	)
	_body.text = str(document.get("text", ""))
	_footer.text = (
		"EVIDENCE WEIGHT %d - %s"
		% [
			int(document.get("evidence_weight", 0)),
			str(document.get("id", document_id)).to_upper(),
		]
	)
	show()
	DocumentDB.mark_read(document_id)
	AudioDirector.play_3d("paper", Vector3.ZERO, -8.0, 1.0, 4.0)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_reader() -> void:
	if not visible:
		return
	hide()
	_current_id = ""
	if DocumentDB.current_document_id != "":
		DocumentDB.close_document()
	closed.emit()


func _on_document_closed(_document_id: String) -> void:
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("pause"):
		close_reader()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
			close_reader()
			get_viewport().set_input_as_handled()
