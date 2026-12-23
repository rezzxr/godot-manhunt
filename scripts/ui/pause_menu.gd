class_name PauseMenu
extends Control

## Pause overlay. Owns only navigation; the HUD decides what actually pauses the
## tree and which sub-panel to open.

signal resume_requested
signal save_requested
signal load_requested
signal settings_requested
signal main_menu_requested
signal quit_requested

var _status: Label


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
	panel.anchor_left = 0.33
	panel.anchor_right = 0.67
	panel.anchor_top = 0.16
	panel.anchor_bottom = 0.84
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 9)
	panel.add_child(layout)
	var title: Label = UITheme.make_title("Paused", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(title)
	_status = UITheme.make_label("", 12, UITheme.TEXT_DIM)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(_status)
	layout.add_child(UITheme.make_spacer(8.0))
	var entries: Array = [
		["RESUME", resume_requested],
		["SAVE GAME", save_requested],
		["LOAD GAME", load_requested],
		["SETTINGS", settings_requested],
		["MAIN MENU", main_menu_requested],
		["QUIT TO DESKTOP", quit_requested],
	]
	for entry: Array in entries:
		var button: Button = UITheme.make_button(str(entry[0]))
		button.pressed.connect((entry[1] as Signal).emit)
		layout.add_child(button)
	layout.add_child(UITheme.make_spacer(8.0))
	var hint: Label = UITheme.make_label(
		"Esc resumes. Progress saves at checkpoints and chapter ends.", 11, UITheme.TEXT_DIM, true
	)
	layout.add_child(hint)


func open_menu() -> void:
	_status.text = (
		"%s  -  chapter %d  -  evidence %d%%"
		% [
			LevelRegistry.get_display_name(GameState.level_id),
			GameState.chapter,
			int(round(DocumentDB.get_evidence_ratio() * 100.0)),
		]
	)
	show()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	AudioDirector.play_ui("click")


func close_menu() -> void:
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause"):
		resume_requested.emit()
		get_viewport().set_input_as_handled()
