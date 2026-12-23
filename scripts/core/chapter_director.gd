extends Node

## Owns the chapter flow: new game, level transitions, chapter cards, checkpoint
## autosaves, death recovery and ending resolution. Levels never load each other
## directly - they ask the director.

const CHAPTERS_PATH: String = "res://data/story/chapters.json"
const DEATH_RELOAD_DELAY: float = 3.0

var chapters: Dictionary = {}
var _last_card_chapter: int = -1
var _pending_restart: bool = false


func _ready() -> void:
	load_chapters()
	EventBus.level_ready.connect(_on_level_ready)
	EventBus.player_died.connect(_on_player_died)


func load_chapters() -> void:
	chapters.clear()
	var data: Dictionary = JsonIO.read_dictionary(CHAPTERS_PATH)
	for raw_chapter: Variant in data.get("chapters", []):
		var chapter: Dictionary = raw_chapter as Dictionary
		chapters[int(chapter.get("number", 0))] = chapter


func start_new_game(difficulty: int = 1) -> void:
	GameState.begin_new_game(difficulty)
	StoryFlags.reset()
	InventorySystem.reset()
	DocumentDB.reset()
	ObjectiveTracker.reset()
	PittyCore.reset()
	SaveManager.current_slot = SaveManager.AUTOSAVE_SLOT
	SaveManager.pending_transform = {}
	_last_card_chapter = -1
	AudioDirector.enable_thunder(true)
	GameLog.info("New game started (difficulty %d)." % difficulty)
	go_to_level(LevelRegistry.FIRST_LEVEL, "start")


func continue_game() -> bool:
	if not SaveManager.has_saves():
		return false
	return SaveManager.continue_latest()


func go_to_level(level_id: String, spawn_id: String = "start") -> void:
	if not LevelRegistry.has_level(level_id):
		GameLog.error("Unknown level id: %s" % level_id)
		return
	var meta: Dictionary = LevelRegistry.get_level(level_id)
	var previous_level: String = GameState.level_id
	GameState.level_id = level_id
	GameState.last_spawn_id = spawn_id
	GameState.set_chapter(int(meta.get("chapter", 1)))
	if previous_level != "" and previous_level != level_id:
		EventBus.level_exited.emit(previous_level)
	AudioDirector.set_music_state(str(meta.get("music", "explore")))
	var title: String = str(meta.get("title", ""))
	var subtitle: String = str(meta.get("subtitle", ""))
	await SceneRouter.change_scene(str(meta.get("scene", "")), title, subtitle)


func _on_level_ready(_level_id: String, _display_name: String) -> void:
	SaveManager.autosave()
	var chapter_number: int = GameState.chapter
	if chapter_number != _last_card_chapter:
		_last_card_chapter = chapter_number
		var chapter: Dictionary = get_chapter_data(chapter_number)
		EventBus.chapter_started.emit(chapter_number, str(chapter.get("title", "")))
		AudioDirector.play_stinger("stinger_low")
	PittyCore.request_comment("chapter_start", {}, true)


func get_chapter_data(chapter_number: int) -> Dictionary:
	if chapters.has(chapter_number):
		return (chapters[chapter_number] as Dictionary).duplicate(true)
	return {"number": chapter_number, "title": "", "subtitle": "", "summary": ""}


func complete_chapter(next_level_id: String = "") -> void:
	var finished_chapter: int = GameState.chapter
	EventBus.chapter_completed.emit(finished_chapter)
	PittyCore.add_trust(2.0)
	var next_chapter: int = finished_chapter + 1
	var chapter: Dictionary = get_chapter_data(next_chapter)
	SaveManager.autosave()
	if next_chapter > 8:
		request_ending()
		return
	GameState.set_chapter(next_chapter)
	var target_level: String = next_level_id
	if target_level == "":
		var levels: Array[String] = LevelRegistry.get_levels_for_chapter(next_chapter)
		target_level = levels[0] if not levels.is_empty() else ""
	if target_level == "":
		request_ending()
		return
	EventBus.chapter_started.emit(next_chapter, str(chapter.get("title", "")))
	_last_card_chapter = next_chapter
	go_to_level(target_level, "start")


func request_ending(forced_ending_id: String = "") -> void:
	EndingManager.resolve_ending(forced_ending_id)


func return_to_main_menu() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	AudioDirector.set_music_state("menu")
	AudioDirector.set_ambience("silence")
	SaveManager.autosave()
	await SceneRouter.change_to_main_menu()


func reload_checkpoint() -> void:
	get_tree().paused = false
	if SaveManager.get_save_info(SaveManager.AUTOSAVE_SLOT).is_empty():
		start_new_game(GameState.difficulty)
		return
	SaveManager.load_game(SaveManager.AUTOSAVE_SLOT)


func _on_player_died() -> void:
	if _pending_restart:
		return
	_pending_restart = true
	AudioDirector.set_heartbeat(false)
	AudioDirector.play_stinger("stinger_low")
	await get_tree().create_timer(DEATH_RELOAD_DELAY).timeout
	_pending_restart = false
	reload_checkpoint()


func is_chapter_complete(chapter_number: int) -> bool:
	return int(StoryFlags.get_flag("chapter_%d_complete" % chapter_number, false)) == 1


func mark_chapter_complete(chapter_number: int) -> void:
	StoryFlags.set_flag("chapter_%d_complete" % chapter_number)
	StoryFlags.add_counter("chapters_completed", 1)


func get_current_chapter() -> Dictionary:
	return get_chapter_data(GameState.chapter)
