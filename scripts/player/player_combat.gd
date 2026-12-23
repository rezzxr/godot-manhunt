class_name PlayerCombat
extends Node

## Melee, guard, dodge and non-graphic stealth takedowns. Hits are resolved by
## distance + facing rather than hitboxes so the outcome stays predictable and
## readable in third person.

const ATTACK_RANGE: float = 2.05
const ATTACK_ARC: float = 0.62
const TAKEDOWN_RANGE: float = 2.35
const ATTACK_COST: float = 11.0
const DODGE_COST: float = 15.0

var blocking: bool = false
var attack_cooldown: float = 0.0
var dodge_cooldown: float = 0.0
var last_hit_time: float = -10.0

var player: PlayerController
var condition: PlayerCondition
var animator: CharacterAnimator
var camera_rig: PlayerCamera

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func setup(
	player_node: PlayerController,
	condition_node: PlayerCondition,
	animator_node: CharacterAnimator,
	camera_node: PlayerCamera
) -> void:
	player = player_node
	condition = condition_node
	animator = animator_node
	camera_rig = camera_node


func _process(delta: float) -> void:
	attack_cooldown = maxf(attack_cooldown - delta, 0.0)
	dodge_cooldown = maxf(dodge_cooldown - delta, 0.0)
	if blocking and condition != null and condition.stamina <= 1.0:
		set_blocking(false)


func set_blocking(value: bool) -> void:
	if value and (condition == null or condition.stamina <= 4.0):
		return
	blocking = value
	if animator != null:
		animator.play_action("block" if value else "idle", 0.25)


func try_attack() -> bool:
	if player == null or condition == null or attack_cooldown > 0.0:
		return false
	if not condition.consume_stamina(ATTACK_COST):
		AudioDirector.play_ui("deny")
		return false
	attack_cooldown = 0.62
	last_hit_time = Time.get_ticks_msec() / 1000.0
	if animator != null:
		animator.play_action("hit", 0.42)
	player.add_camera_shake(0.09, 0.16)
	AudioDirector.play_3d(
		"whoosh",
		player.global_position + Vector3(0.0, 1.3, 0.0),
		-4.0,
		_rng.randf_range(0.92, 1.08)
	)
	EventBus.noise_emitted.emit(player.global_position, 0.55, "player")
	var target: Node = _find_target(ATTACK_RANGE, false)
	if target != null:
		target.call("take_hit", 1.0, player.global_position, false)
		AudioDirector.play_3d(
			"impact_flesh",
			target.call("get_chest_position") as Vector3,
			-2.0,
			_rng.randf_range(0.9, 1.1)
		)
		player.add_camera_shake(0.24, 0.22)
		if condition != null:
			condition.add_panic(-2.0)
		return true
	return false


func try_takedown() -> bool:
	if player == null or condition == null:
		return false
	var target: Node = _find_target(TAKEDOWN_RANGE, true)
	if target == null:
		EventBus.toast_requested.emit("No unaware target within reach")
		AudioDirector.play_ui("deny")
		return false
	if bool(target.call("is_neutralized")):
		return false
	player.begin_takedown(target)
	target.call("take_hit", 99.0, player.global_position, true)
	condition.reduce_panic(18.0)
	if animator != null:
		animator.play_action("takedown", 1.1)
	AudioDirector.play_stinger("takedown")
	AudioDirector.play_3d("impact_flesh", target.call("get_chest_position") as Vector3, -1.0, 0.85)
	EventBus.noise_emitted.emit(player.global_position, 0.45, "player")
	EventBus.story_event.emit("nonlethal_takedown", {"target": target.name})
	return true


func try_dodge(direction: Vector3) -> bool:
	if player == null or condition == null or dodge_cooldown > 0.0:
		return false
	if not condition.consume_stamina(DODGE_COST):
		return false
	dodge_cooldown = 1.1
	var dir: Vector3 = direction
	if dir.length_squared() < 0.05:
		dir = -player.global_transform.basis.z
	player.apply_dodge(dir.normalized())
	if animator != null:
		animator.play_action("stumble", 0.4)
	AudioDirector.play_3d("whoosh", player.global_position, -6.0, 1.2)
	EventBus.noise_emitted.emit(player.global_position, 0.3, "player")
	return true


func _find_target(max_distance: float, require_unaware: bool) -> Node:
	var player_position: Vector3 = player.get_chest_position()
	var forward: Vector3 = -player.global_transform.basis.z
	var best: Node = null
	var best_score: float = -1.0
	var candidates: Array[Node] = player.get_tree().get_nodes_in_group("npc")
	for raw_npc: Node in candidates:
		if not raw_npc.has_method("is_neutralized"):
			continue
		if bool(raw_npc.call("is_neutralized")):
			continue
		var npc_position: Vector3 = raw_npc.call("get_chest_position") as Vector3
		var offset: Vector3 = npc_position - player_position
		var distance: float = offset.length()
		if distance > max_distance or distance < 0.01:
			continue
		var facing: float = forward.dot(offset.normalized())
		if facing < ATTACK_ARC:
			continue
		if require_unaware and not bool(raw_npc.call("is_unaware")):
			continue
		var score: float = facing * 2.0 - distance * 0.25
		if score > best_score:
			best_score = score
			best = raw_npc
	return best


func is_blocking() -> bool:
	return blocking
