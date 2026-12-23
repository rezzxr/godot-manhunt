extends Control

## Chapter replay screen. A chapter unlocks when a save has reached it or the
## previous chapter has been completed. Starting one begins a fresh run at that
## chapter's first level; it does not overwrite the existing saves until the new
## level autosaves.

const CHAPTER_COUNT: int = 8

var _list: VBoxContainer
var _status: Label
var _max_reached_chapter: int = 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_max_reached_chapter = _compute_max_chapter()
	_build()
	AudioDirector.set_music_state("menu", 0.8)
	AudioDirector.set_ambience("silence", 0.5)


func _compute_max_chapter() -> int:
	var reached: int = 1
	for info: Dictionary in SaveManager.list_slots():
		if bool(info.get("exists", false)):
			reached = maxi(reached, int(info.get("chapter", 1)))
	for chapter: int in range(1, CHAPTER_COUNT + 1):
		if chapter > 1 and ChapterDirector.is_chapter_complete(chapter):
			reached = maxi(reached, chapter + 1)
	return clampi(reached, 1, CHAPTER_COUNT)


func _is_unlocked(chapter: int) -> bool:
	if chapter <= 1:
		return true
	if chapter <= _max_reached_chapter:
		return true
	return ChapterDirector.is_chapter_complete(chapter - 1)


func _build() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Color(0.021, 0.025, 0.028, 1.0)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var glow: ColorRect = ColorRect.new()
	glow.color = Color(0.21, 0.07, 0.06, 0.18)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
	glow.anchor_left = 0.0
	glow.anchor_right = 1.0
	glow.anchor_top = 0.0
	glow.anchor_bottom = 0.0
	glow.offset_bottom = 220.0

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	column.anchor_left = 0.09
	column.anchor_right = 0.91
	column.anchor_top = 0.07
	column.anchor_bottom = 0.93
	column.offset_left = 0.0
	column.offset_right = 0.0
	column.offset_top = 0.0
	column.offset_bottom = 0.0

	var header: HBoxContainer = HBoxContainer.new()
	column.add_child(header)
	var title: Label = UITheme.make_title("Chapters", 40)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back_button: Button = UITheme.make_button("Back [Esc]", 150.0)
	back_button.pressed.connect(_on_back)
	header.add_child(back_button)
	var subtitle: Label = UITheme.make_label(
		(
			"Replay a chapter. Chapters unlock as saves reach them, or when the\n"
			+ "previous chapter is finished. Beginning one starts a fresh run there."
		),
		13,
		UITheme.TEXT_DIM,
		true
	)
	column.add_child(subtitle)
	var rule: ColorRect = ColorRect.new()
	rule.color = Color(0.32, 0.18, 0.15, 0.7)
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	column.add_child(rule)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_status = UITheme.make_label("", 12, UITheme.TEXT_DIM, true)
	column.add_child(_status)

	for chapter: int in range(1, CHAPTER_COUNT + 1):
		_list.add_child(_build_row(chapter))


func _build_row(chapter: int) -> Control:
	var data: Dictionary = ChapterDirector.get_chapter_data(chapter)
	var unlocked: bool = _is_unlocked(chapter)
	var row_panel: PanelContainer = UITheme.make_panel(0.66 if unlocked else 0.4)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row_panel.add_child(row)
	var number: Label = UITheme.make_label(
		"%02d" % chapter, 28, UITheme.ACCENT_BRIGHT if unlocked else UITheme.TEXT_DIM
	)
	number.custom_minimum_size = Vector2(58.0, 0.0)
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(number)
	var text_column: VBoxContainer = VBoxContainer.new()
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.add_theme_constant_override("separation", 2)
	row.add_child(text_column)
	var entry_title: String = str(data.get("title", "CHAPTER %d" % chapter)).to_upper()
	var heading: Label = UITheme.make_label(
		entry_title, 18, UITheme.TEXT if unlocked else UITheme.TEXT_DIM
	)
	text_column.add_child(heading)
	var date_text: String = str(data.get("date", ""))
	var summary: Label = UITheme.make_label(
		"%s  -  %s" % [date_text, str(data.get("summary", ""))], 12, UITheme.TEXT_DIM, true
	)
	text_column.add_child(summary)
	var begin_button: Button = UITheme.make_button("BEGIN" if unlocked else "LOCKED", 140.0)
	begin_button.disabled = not unlocked
	if unlocked:
		begin_button.pressed.connect(_start_chapter.bind(chapter))
	row.add_child(begin_button)
	return row_panel


func _start_chapter(chapter: int) -> void:
	var levels: Array[String] = LevelRegistry.get_levels_for_chapter(chapter)
	if levels.is_empty():
		_status.text = "That chapter has no level registered."
		return
	var difficulty: int = clampi(GameState.difficulty, 0, 2)
	GameState.begin_new_game(difficulty)
	StoryFlags.reset()
	InventorySystem.reset()
	DocumentDB.reset()
	ObjectiveTracker.reset()
	PittyCore.reset()
	SaveManager.current_slot = SaveManager.AUTOSAVE_SLOT
	SaveManager.pending_transform = {}
	SaveManager.pending_spawn_id = ""
	AudioDirector.enable_thunder(true)
	AudioDirector.play_ui("confirm")
	ChapterDirector.go_to_level(levels[0], "start")


func _on_back() -> void:
	ChapterDirector.return_to_main_menu()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_on_back()
		get_viewport().set_input_as_handled()
