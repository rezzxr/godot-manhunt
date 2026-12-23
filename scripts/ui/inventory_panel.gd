class_name InventoryPanel
extends Control

## Carry inventory: compact item list, description and a single contextual use
## action. Quest documents live in the archive, not here.

signal closed

var _list: VBoxContainer
var _detail_title: Label
var _detail_body: Label
var _use_button: Button
var _selected_id: String = ""
var _rows: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	hide()
	InventorySystem.inventory_changed.connect(_refresh)


func _build() -> void:
	UITheme.dim_background(self)
	var panel: PanelContainer = UITheme.make_panel(0.97)
	add_child(panel)
	panel.anchor_left = 0.22
	panel.anchor_right = 0.78
	panel.anchor_top = 0.12
	panel.anchor_bottom = 0.88
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	panel.add_child(layout)
	var header: HBoxContainer = HBoxContainer.new()
	layout.add_child(header)
	var title: Label = UITheme.make_title("CARRY", 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button: Button = UITheme.make_button("Close [I]", 130.0)
	close_button.pressed.connect(close_panel)
	header.add_child(close_button)
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(columns)
	var list_panel: PanelContainer = UITheme.make_panel(0.6)
	list_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_panel.size_flags_stretch_ratio = 1.15
	columns.add_child(list_panel)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_panel.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	var detail_panel: PanelContainer = UITheme.make_panel(0.6)
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(detail_panel)
	var detail: VBoxContainer = VBoxContainer.new()
	detail.add_theme_constant_override("separation", 8)
	detail_panel.add_child(detail)
	_detail_title = UITheme.make_label("Select an item", 18, UITheme.TEXT)
	detail.add_child(_detail_title)
	_detail_body = UITheme.make_label("", 14, UITheme.TEXT_DIM, true)
	_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(_detail_body)
	_use_button = UITheme.make_button("Use", 130.0)
	_use_button.disabled = true
	_use_button.pressed.connect(_use_selected)
	detail.add_child(_use_button)
	var footer: Label = UITheme.make_label(
		"Medical items and batteries are consumed on use.", 12, UITheme.TEXT_DIM
	)
	layout.add_child(footer)


func open_panel() -> void:
	show()
	_selected_id = ""
	_refresh()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_panel() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func _refresh() -> void:
	if not is_inside_tree():
		return
	for child: Node in _list.get_children():
		child.queue_free()
	_rows.clear()
	var entries: Array[Dictionary] = InventorySystem.get_entries()
	if entries.is_empty():
		_list.add_child(UITheme.make_label("Empty pockets.", 15, UITheme.TEXT_DIM))
		_detail_title.text = "Nothing carried"
		_detail_body.text = "Search desks, lockers and shelves."
		_use_button.disabled = true
		return
	for entry: Dictionary in entries:
		var item_id: String = str(entry.get("id", ""))
		var count: int = int(entry.get("count", 1))
		var label_text: String = str(entry.get("display_name", item_id))
		if count > 1:
			label_text += "  x%d" % count
		var button: Button = UITheme.make_button(label_text)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_select.bind(item_id))
		_list.add_child(button)
		_rows[item_id] = entry
	if not _rows.has(_selected_id) and not _rows.is_empty():
		_select(str((_rows.keys()[0]) as String))


func _select(item_id: String) -> void:
	_selected_id = item_id
	var entry: Dictionary = _rows.get(item_id, {}) as Dictionary
	_detail_title.text = str(entry.get("display_name", item_id))
	_detail_body.text = str(entry.get("description", "No description."))
	_use_button.disabled = not bool(entry.get("usable", false))
	_use_button.text = "Use" if bool(entry.get("usable", false)) else "Cannot use here"


func _use_selected() -> void:
	if _selected_id.is_empty():
		return
	if InventorySystem.use_item(_selected_id):
		AudioDirector.play_ui("confirm")
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("inventory") or event.is_action_pressed("pause"):
		close_panel()
		get_viewport().set_input_as_handled()
