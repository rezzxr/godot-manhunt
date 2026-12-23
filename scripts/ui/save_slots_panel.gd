class_name SaveSlotsPanel
extends Control

## Save / load browser for six slots: one autosave and five manual. Autosave is
## write-protected; manual slots can be overwritten or deleted.

signal closed
signal slot_loaded(slot: int)

var mode: String = "load"

var _rows: VBoxContainer
var _title: Label
var _hint: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	hide()


func _build() -> void:
	UITheme.dim_background(self)
	var panel: PanelContainer = UITheme.make_panel(0.97)
	add_child(panel)
	panel.anchor_left = 0.2
	panel.anchor_right = 0.8
	panel.anchor_top = 0.1
	panel.anchor_bottom = 0.9
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	panel.add_child(layout)
	var header: HBoxContainer = HBoxContainer.new()
	layout.add_child(header)
	_title = UITheme.make_title("Load", 24)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	var back: Button = UITheme.make_button("Back", 120.0)
	back.pressed.connect(close_panel)
	header.add_child(back)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)
	_hint = UITheme.make_label("", 12, UITheme.TEXT_DIM)
	layout.add_child(_hint)


func open_panel(panel_mode: String) -> void:
	mode = panel_mode
	_title.text = "SAVE GAME" if mode == "save" else "LOAD GAME"
	_hint.text = (
		"Manual slots are separate from the autosave checkpoint."
		if mode == "save"
		else "Loading replaces unsaved progress."
	)
	_refresh()
	show()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_panel() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func _refresh() -> void:
	for child: Node in _rows.get_children():
		child.queue_free()
	for info: Dictionary in SaveManager.list_slots():
		var slot: int = int(info.get("slot", 0))
		_rows.add_child(_build_row(slot, info))


func _build_row(slot: int, info: Dictionary) -> Control:
	var exists: bool = bool(info.get("exists", false))
	var row_panel: PanelContainer = UITheme.make_panel(0.55)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row_panel.add_child(row)
	var slot_text: String = "AUTOSAVE" if slot == 0 else "SLOT %02d" % slot
	var name_label: Label = UITheme.make_label(
		slot_text, 15, UITheme.ACCENT_BRIGHT if slot == 0 else UITheme.TEXT
	)
	name_label.custom_minimum_size = Vector2(110.0, 0.0)
	row.add_child(name_label)
	var detail: Label
	if exists:
		detail = (
			UITheme
			. make_label(
				(
					"%s  -  chapter %d  -  %s  -  %d docs  -  %s"
					% [
						str(info.get("level_display", "Unknown")),
						int(info.get("chapter", 1)),
						_format_time(float(info.get("play_time", 0.0))),
						int(info.get("documents", 0)),
						str(info.get("timestamp", "")),
					]
				),
				12,
				UITheme.TEXT_DIM
			)
		)
	else:
		detail = UITheme.make_label("Empty", 12, UITheme.TEXT_DIM)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(detail)
	if mode == "save" and slot != 0:
		var save_button: Button = UITheme.make_button("Save", 96.0)
		save_button.pressed.connect(_save_slot.bind(slot))
		row.add_child(save_button)
	if exists:
		var load_button: Button = UITheme.make_button("Load", 96.0)
		load_button.pressed.connect(_load_slot.bind(slot))
		row.add_child(load_button)
		var delete_button: Button = UITheme.make_button("Delete", 96.0)
		delete_button.pressed.connect(_delete_slot.bind(slot))
		row.add_child(delete_button)
	return row_panel


func _save_slot(slot: int) -> void:
	if not SaveManager.save_game(slot, false):
		EventBus.toast_requested.emit("Could not write that slot.")
		return
	AudioDirector.play_ui("confirm")
	_refresh()


func _load_slot(slot: int) -> void:
	hide()
	get_tree().paused = false
	if SaveManager.load_game(slot):
		AudioDirector.play_ui("confirm")
		slot_loaded.emit(slot)
		closed.emit()
	else:
		show()
		EventBus.toast_requested.emit("That slot could not be loaded.")


func _delete_slot(slot: int) -> void:
	SaveManager.delete_slot(slot)
	AudioDirector.play_ui("click")
	_refresh()


func _format_time(seconds: float) -> String:
	var total: int = int(seconds)
	return "%02d:%02d:%02d" % [total / 3600, (total % 3600) / 60, total % 60]


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		close_panel()
		get_viewport().set_input_as_handled()
