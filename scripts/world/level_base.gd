class_name LevelBase
extends Node3D

## Shared runtime for every chapter level: builds architecture, bakes navigation,
## spawns LENNY, guards and story characters, then hands control to the level
## script for objectives, documents, triggers and exits.

const PLAYER_SCENE: PackedScene = preload("res://scenes/characters/lenny.tscn")
const GUARD_SCENE: PackedScene = preload("res://scenes/npc/guard.tscn")
const STORY_NPC_SCENE: PackedScene = preload("res://scenes/npc/story_npc.tscn")
const DocumentPickupScript = preload("res://scripts/interaction/document_pickup.gd")
const ItemPickupScript = preload("res://scripts/interaction/item_pickup.gd")
const ExitScript = preload("res://scripts/interaction/level_exit.gd")
const TriggerScript = preload("res://scripts/interaction/level_trigger.gd")
const SwitchScript = preload("res://scripts/interaction/story_switch.gd")
const Props = preload("res://scripts/world/prop_factory.gd")
const Materials = preload("res://scripts/world/material_library.gd")
const LightingRig = preload("res://scripts/world/lighting_rig.gd")

var builder: LevelBuilder
var nav_region: NavigationRegion3D
var player: PlayerController
var guards: Array[NpcGuard] = []
var story_characters: Array[NpcCharacter] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _triggers: Dictionary = {}
var _switches: Dictionary = {}
var _checkpoint_ids: Dictionary = {}
var _announced: bool = false
var _startup_spawn: Vector3 = Vector3.ZERO


func _ready() -> void:
	add_to_group("gameplay_level")
	_build_level()


# --- Virtual API for level scripts -----------------------------------------


func get_level_id() -> String:
	return ""


func get_map_rows() -> Array[String]:
	return []


func get_zone_rows() -> Array[String]:
	return []


func get_theme() -> String:
	return "asylum"


func is_indoor_level() -> bool:
	return true


func get_spawn_yaw() -> float:
	return 0.0


func get_guard_setup() -> Array[Dictionary]:
	return []


func get_character_setup() -> Array[Dictionary]:
	return []


func configure_level() -> void:
	pass


func on_trigger(_trigger_id: String) -> void:
	pass


func on_switch(_switch_id: String, _state: bool) -> void:
	pass


# --- Build pipeline ---------------------------------------------------------


func _build_level() -> void:
	var level_id: String = get_level_id()
	if level_id.is_empty():
		GameLog.error("LevelBase without a level id.")
		return
	rng.seed = hash(level_id)
	GameState.level_id = level_id
	var chapter_number: int = LevelRegistry.get_chapter(level_id)
	if chapter_number > 0:
		GameState.set_chapter(chapter_number)
	var meta: Dictionary = LevelRegistry.get_level(level_id)
	AudioDirector.set_ambience(str(meta.get("ambience", "hospital")))
	AudioDirector.set_music_state(str(meta.get("music", "explore")))
	GameLog.info("Building level %s" % level_id)
	builder = LevelBuilder.new()
	if not builder.setup(
		self, get_map_rows(), get_zone_rows(), get_theme(), not is_indoor_level(), level_id
	):
		GameLog.error("Level %s failed validation." % level_id)
		return
	builder.build()
	nav_region = NavBuilder.build_for_level(self, builder.get_nav_centers(), LevelBuilder.CELL_SIZE)
	if nav_region != null:
		nav_region.name = "Navigation"
	_spawn_player()
	_spawn_guards()
	_spawn_characters()
	configure_level()
	_connect_level_signals()
	_announce_ready.call_deferred()


func _connect_level_signals() -> void:
	EventBus.story_event.connect(_on_story_event)


func _on_story_event(event_name: String, payload: Dictionary) -> void:
	if event_name == "switch_used":
		var switch_id: String = str(payload.get("id", ""))
		var state: bool = bool(payload.get("state", false))
		if _switches.has(switch_id):
			on_switch(switch_id, state)


func _announce_ready() -> void:
	if _announced or builder == null:
		return
	_announced = true
	EventBus.level_ready.emit(get_level_id(), LevelRegistry.get_display_name(get_level_id()))


func _spawn_player() -> void:
	var spawn: Dictionary = _resolve_spawn()
	player = PLAYER_SCENE.instantiate() as PlayerController
	if player == null:
		GameLog.error("Player scene failed to instantiate.")
		return
	add_child(player)
	player.global_position = spawn.get("position", Vector3(0.0, 0.2, 0.0)) as Vector3
	player.rotation.y = float(spawn.get("yaw", 0.0))
	player.respawn_at(player.global_position, player.rotation.y)
	_startup_spawn = player.global_position
	GameState.last_spawn_id = str(spawn.get("spawn_id", "start"))
	SaveManager.pending_transform = {}
	SaveManager.pending_spawn_id = ""


func _resolve_spawn() -> Dictionary:
	if not SaveManager.pending_transform.is_empty():
		var transform_data: Dictionary = SaveManager.pending_transform
		var position_data: Variant = transform_data.get("position", [])
		if position_data is Array and (position_data as Array).size() >= 3:
			var packed: Array = position_data as Array
			return {
				"position": Vector3(float(packed[0]), float(packed[1]) + 0.1, float(packed[2])),
				"yaw": float(transform_data.get("yaw", 0.0)),
				"spawn_id": "saved",
			}
	var spawn_id: String = str(GameState.last_spawn_id)
	if spawn_id.is_empty() or spawn_id == "saved":
		spawn_id = "start"
	if not builder.spawn_points.has(spawn_id):
		spawn_id = "start"
	return {
		"position": builder.get_spawn_point(spawn_id) + Vector3(0.0, 0.15, 0.0),
		"yaw": get_spawn_yaw(),
		"spawn_id": spawn_id,
	}


func _spawn_guards() -> void:
	var setup: Array[Dictionary] = get_guard_setup()
	for entry: Dictionary in setup:
		var guard: NpcGuard = _create_guard(entry)
		if guard != null:
			guards.append(guard)


func _create_guard(entry: Dictionary) -> NpcGuard:
	var guard: NpcGuard = GUARD_SCENE.instantiate() as NpcGuard
	if guard == null:
		return null
	var route: Array[Vector3] = []
	for cell_value: Variant in entry.get("route", []):
		if cell_value is Vector2i:
			route.append(builder.cell_center(cell_value as Vector2i) + Vector3(0.0, 0.1, 0.0))
	var start_position: Vector3 = builder.get_spawn_point("start")
	if entry.has("cell") and entry.get("cell") is Vector2i:
		start_position = builder.cell_center(entry.get("cell") as Vector2i) + Vector3(0.0, 0.1, 0.0)
	elif not route.is_empty():
		start_position = route[0]
	var guard_id: String = str(entry.get("id", "guard_%d" % guards.size()))
	var profile: String = str(entry.get("profile", CharacterProfiles.GUARD))
	guard.configure(guard_id, profile, route, bool(entry.get("loop", true)))
	guard.position = start_position
	guard.rotation.y = float(entry.get("yaw", 0.0))
	add_child(guard)
	return guard


func _spawn_characters() -> void:
	for entry: Dictionary in get_character_setup():
		var character: NpcCharacter = STORY_NPC_SCENE.instantiate() as NpcCharacter
		if character == null:
			return
		character.npc_id = str(entry.get("id", "npc"))
		character.profile_id = str(entry.get("profile", CharacterProfiles.RIZOR))
		character.speaker_name = str(entry.get("name", "NPC"))
		character.dialogue_id = str(entry.get("dialogue", ""))
		character.facing_yaw = float(entry.get("yaw", 0.0))
		character.track_player = bool(entry.get("track", true))
		var cell_value: Variant = entry.get("cell", Vector2i(-1, -1))
		var position: Vector3 = (
			builder.cell_center(cell_value as Vector2i) if cell_value is Vector2i else Vector3.ZERO
		)
		character.position = position
		character.rotation.y = character.facing_yaw
		add_child(character)
		story_characters.append(character)


# --- Helpers used by level scripts -----------------------------------------


func world_point(cell: Vector2i, height_offset: float = 0.0) -> Vector3:
	return builder.cell_center(cell) + Vector3(0.0, height_offset, 0.0)


func make_route(cells: Array[Vector2i]) -> Array[Vector3]:
	var route: Array[Vector3] = []
	for cell: Vector2i in cells:
		route.append(builder.cell_center(cell) + Vector3(0.0, 0.1, 0.0))
	return route


func add_document(
	cell: Vector2i, document_id: String, height: float = 0.95, yaw: float = 0.0
) -> DocumentPickup:
	var pickup: DocumentPickup = DocumentPickupScript.new()
	pickup.name = "Doc_" + document_id
	pickup.document_id = document_id
	pickup.position = world_point(cell, height)
	pickup.rotation.y = yaw
	add_child(pickup)
	return pickup


func add_item(cell: Vector2i, item_id: String, amount: int = 1, height: float = 0.15) -> ItemPickup:
	var pickup: ItemPickup = ItemPickupScript.new()
	pickup.name = "Item_%s_%d_%d" % [item_id, cell.x, cell.y]
	pickup.item_id = item_id
	pickup.amount = amount
	pickup.position = world_point(cell, height)
	add_child(pickup)
	return pickup


func add_switch(
	cell: Vector2i,
	switch_id: String,
	label: String,
	starts_on: bool = false,
	requires_flag: String = "",
	yaw: float = 0.0
) -> StorySwitch:
	var lever: StorySwitch = SwitchScript.new()
	lever.name = "Switch_" + switch_id
	lever.switch_id = switch_id
	lever.label = label
	lever.starts_on = starts_on
	lever.requires_flag = requires_flag
	lever.position = world_point(cell)
	lever.rotation.y = yaw
	add_child(lever)
	_switches[switch_id] = lever
	return lever


func add_exit(
	cell: Vector2i,
	target_level: String,
	completes_chapter: bool = false,
	prompt: String = "",
	required_flag: String = "",
	sign_text: String = "EXIT",
	yaw: float = 0.0
) -> LevelExit:
	var exit_node: LevelExit = ExitScript.new()
	exit_node.name = "Exit_%s" % target_level
	exit_node.target_level = target_level
	exit_node.completes_chapter = completes_chapter
	exit_node.exit_prompt = prompt if not prompt.is_empty() else "Leave for %s" % target_level
	exit_node.required_flag = required_flag
	exit_node.exit_sign_text = sign_text
	exit_node.position = world_point(cell)
	exit_node.rotation.y = yaw
	add_child(exit_node)
	return exit_node


func add_trigger(
	cell: Vector2i, trigger_id: String, size: Vector3 = Vector3(3.2, 2.6, 3.2), once: bool = true
) -> LevelTrigger:
	var trigger: LevelTrigger = TriggerScript.new()
	trigger.name = "Trigger_" + trigger_id
	trigger.trigger_id = trigger_id
	trigger.trigger_size = size
	trigger.once = once
	trigger.position = world_point(cell)
	trigger.triggered.connect(_on_trigger_fired)
	add_child(trigger)
	_triggers[trigger_id] = trigger
	return trigger


func add_checkpoint(cell: Vector2i, checkpoint_id: String) -> LevelTrigger:
	_checkpoint_ids[checkpoint_id] = true
	return add_trigger(cell, checkpoint_id, Vector3(3.0, 2.6, 3.0), true)


func _on_trigger_fired(trigger_id: String) -> void:
	if _checkpoint_ids.has(trigger_id):
		EventBus.checkpoint_reached.emit(trigger_id)
		SaveManager.autosave()
		EventBus.toast_requested.emit("Checkpoint")
	on_trigger(trigger_id)


func start_dialogue(dialogue_id: String, once_flag: String = "") -> bool:
	if DialogueRunner.is_active() or dialogue_id.is_empty():
		return false
	var flag: String = once_flag
	if flag.is_empty():
		flag = "dialogue_%s_seen" % dialogue_id
	if StoryFlags.has_flag(flag):
		return false
	if not DialogueRunner.start(dialogue_id, {"level": get_level_id()}):
		return false
	StoryFlags.set_flag(flag)
	GameState.set_world_value("dialogue_%s" % dialogue_id, "seen", true)
	return true


func announce_objective(
	objective_id: String, title: String, description: String, optional: bool = false
) -> void:
	ObjectiveTracker.add_objective(objective_id, title, description, 1, optional)


func finish_objective(objective_id: String) -> void:
	if ObjectiveTracker.is_complete(objective_id):
		return
	ObjectiveTracker.complete(objective_id)
	EventBus.toast_requested.emit("Objective complete: %s" % objective_id.replace("_", " "))


func get_surface_at(world_position: Vector3) -> String:
	if builder == null:
		return "concrete"
	return builder.get_surface_name(world_position)


func is_player_ready() -> bool:
	return player != null and is_instance_valid(player)


# --- Scenery helpers --------------------------------------------------------


func add_scene_light(
	parent: Node3D, light_position: Vector3, energy: float = 2.0, range_value: float = 8.0
) -> OmniLight3D:
	var light: OmniLight3D = LightingRig.ceiling_light(parent, light_position, energy, range_value)
	light.shadow_enabled = SettingsManager.graphics_quality >= QualityPresets.HIGH
	return light


func add_prop_box(
	parent: Node3D,
	size: Vector3,
	local_position: Vector3,
	material_name: String = "dark_steel",
	collision: bool = false
) -> MeshInstance3D:
	var material: Material = _material_by_name(material_name)
	var mesh: MeshInstance3D = Props.box_piece(
		parent, size, local_position, material, Vector3.ZERO, true, "SceneBox"
	)
	if collision:
		var body: StaticBody3D = StaticBody3D.new()
		body.name = "SceneBoxBody"
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = local_position
		var shape: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
		parent.add_child(body)
	return mesh


func _material_by_name(material_name: String) -> Material:
	match material_name:
		"dark_steel":
			return Materials.dark_steel()
		"brushed_steel":
			return Materials.brushed_steel()
		"rusted_metal":
			return Materials.rusted_metal()
		"old_wood":
			return Materials.old_wood()
		"cracked_concrete":
			return Materials.cracked_concrete()
		"hospital_plaster":
			return Materials.hospital_plaster()
		"lab_wall":
			return Materials.lab_wall()
		"warning_paint":
			return Materials.warning_paint()
		_:
			return Materials.dark_steel()
