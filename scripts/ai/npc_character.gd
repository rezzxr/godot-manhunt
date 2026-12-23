class_name NpcCharacter
extends Node3D

## Non-hostile story character (Dr. Rizor, Dr. Chen, patients, clerks). Idles in
## place, tracks the player with head and shoulders and owns one dialogue tree.

@export var npc_id: String = "npc"
@export var profile_id: String = "rizor"
@export var speaker_name: String = "DR. RIZOR"
@export var dialogue_id: String = ""
@export var facing_yaw: float = 0.0
@export var track_player: bool = true

var _player: Node3D = null
var _look_timer: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var rig: HumanoidRig = $Rig
@onready var talk_zone: DialogueInteractable = $TalkZone


func _ready() -> void:
	_rng.randomize()
	add_to_group("story_npc")
	rotation.y = facing_yaw
	rig.configure(profile_id)
	rig.set_locomotion(0.0, 1.9, false, true)
	if talk_zone != null:
		talk_zone.setup(self, dialogue_id, speaker_name)
	_player = get_tree().get_first_node_in_group("player")
	EventBus.dialogue_finished.connect(_on_dialogue_finished)


func _process(delta: float) -> void:
	if not track_player:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	if _player == null:
		return
	var offset: Vector3 = _player.global_position - global_position
	var flat_distance: float = MathUtils.flat(offset).length()
	if flat_distance > 5.5:
		rig.set_look_direction(Vector3.ZERO, 0.0)
		return
	rig.set_look_direction(offset.normalized(), 0.75)
	if DialogueRunner.is_active():
		return
	_look_timer -= delta
	if _look_timer <= 0.0:
		_look_timer = _rng.randf_range(2.0, 4.0)
		rotation.y = lerp_angle(rotation.y, atan2(-offset.x, -offset.z), 0.55)


func start_conversation(player: Node3D) -> bool:
	if DialogueRunner.is_active() or dialogue_id.is_empty():
		return false
	var started: bool = DialogueRunner.start(dialogue_id, {"npc": npc_id, "speaker": speaker_name})
	if started and player != null:
		var offset: Vector3 = player.global_position - global_position
		rotation.y = atan2(-offset.x, -offset.z)
		rig.set_look_direction(offset.normalized(), 1.0)
		EventBus.story_event.emit("talked_to", {"npc": npc_id, "dialogue": dialogue_id})
	return started


func is_talking() -> bool:
	return DialogueRunner.is_active()


func get_display_name() -> String:
	return speaker_name


func get_chest_position() -> Vector3:
	return global_position + Vector3(0.0, 1.25, 0.0)


func _on_dialogue_finished(_dialogue_id: String) -> void:
	rig.set_look_direction(Vector3.ZERO, 0.0)
