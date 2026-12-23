class_name NpcGuard
extends CharacterBody3D

## Hostile private security / orderly. A readable seven-state loop: patrol, grow
## suspicious, investigate a noise, chase, search, give up, return. Downed by
## melee or a stealth takedown; never gory, never falls through the floor.

const GRAVITY: float = 10.5
const ARRIVE_DISTANCE: float = 1.0
const ATTACK_RANGE: float = 1.95

const BARKS_SUSPICIOUS: Array[String] = [
	"Who is there?",
	"Stop. Identify yourself.",
	"Something moved. Show yourself.",
	"Security. Come out slowly.",
]
const BARKS_ALERT: Array[String] = [
	"Hey! Stop!",
	"Runner in the corridor!",
	"Contact! East side!",
	"Don't move!",
]
const BARKS_SEARCH: Array[String] = [
	"Check the rooms.",
	"Fan out. Find the patient.",
	"Stay sharp. He cannot be far.",
	"Heading for the stairwell.",
]
const BARKS_PATROL: Array[String] = [
	"West corridor clear.",
	"Nothing on this floor.",
	"Checking the next room.",
	"Radio check. Nothing to report.",
]
const BARKS_LOST: Array[String] = [
	"Lost him. Sweeping back.",
	"Nothing. Keep the exits covered.",
	"He is in the walls somewhere.",
]

@export var npc_id: String = "guard"
@export var profile_id: String = "guard"
@export var patrol_speed: float = 1.35
@export var chase_speed: float = 3.45
@export var attack_damage: float = 13.0
@export var awareness_multiplier: float = 1.0
@export var uses_flashlight: bool = true

var machine: NpcStateMachine = NpcStateMachine.new()
var patrol: PatrolSystem = PatrolSystem.new()
var alertness: float = 0.0
var health: float = 2.0
var neutralized: bool = false
var current_speed: float = 0.0
var display_name: String = "PRIVATE SECURITY"

var _player: PlayerController
var _move_target: Vector3 = Vector3.ZERO
var _has_move_target: bool = false
var _idle_timer: float = 2.0
var _state_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _step_timer: float = 0.0
var _bark_cooldown: float = 0.0
var _lost_sight_timer: float = 0.0
var _search_points: Array[Vector3] = []
var _search_index: int = 0
var _last_known: Vector3 = Vector3.ZERO
var _spawn_position: Vector3 = Vector3.ZERO
var _spawn_yaw: float = 0.0
var _look_direction: Vector3 = Vector3.ZERO
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _route_data: Array[Vector3] = []
var _route_loop: bool = true
var _configured: bool = false

@onready var rig: HumanoidRig = $Rig
@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var perception: NpcPerception = $Perception
@onready var collision: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	_rng.randomize()
	add_to_group("npc")
	collision_layer = 4
	collision_mask = 1 | 2
	_spawn_position = global_position
	_spawn_yaw = rotation.y
	if not _configured:
		configure(npc_id, profile_id, _route_data, _route_loop)
	rig.configure(profile_id)
	perception.setup(self)
	agent.path_desired_distance = 0.7
	agent.target_desired_distance = 0.95
	agent.radius = 0.44
	agent.height = 1.75
	agent.max_speed = chase_speed
	agent.avoidance_enabled = false
	agent.target_position = global_position
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	EventBus.noise_emitted.connect(_on_noise_emitted)
	EventBus.player_died.connect(_on_player_died)
	EventBus.alarm_changed.connect(_on_alarm_changed)
	if uses_flashlight:
		rig.set_flashlight_enabled(false)
	if patrol.has_points():
		_enter_state(NpcStateMachine.STATE_PATROL)
		_move_target = patrol.current_point()
		_has_move_target = true
	else:
		_enter_state(NpcStateMachine.STATE_IDLE)


func configure(
	id: String, character_profile: String, route: Array[Vector3], loop_route: bool = true
) -> void:
	awareness_multiplier = GameState.difficulty_awareness_scale()
	npc_id = id
	profile_id = character_profile
	_route_data = route.duplicate()
	_route_loop = loop_route
	patrol.configure(_route_data, _route_loop, [])
	display_name = CharacterProfiles.display_name(profile_id)
	_configured = true
	if is_inside_tree() and rig != null:
		rig.configure(profile_id)


func _physics_process(delta: float) -> void:
	_attack_cooldown = maxf(_attack_cooldown - delta, 0.0)
	_bark_cooldown = maxf(_bark_cooldown - delta, 0.0)
	if neutralized:
		velocity.x = move_toward(velocity.x, 0.0, 18.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 18.0 * delta)
		_apply_gravity(delta)
		move_and_slide()
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	perception.update_perception(delta)
	_update_alertness(delta)
	_update_state(delta)
	_update_movement(delta)
	_update_body(delta)
	_apply_gravity(delta)
	move_and_slide()
	_step_timer -= delta
	if _step_timer <= 0.0 and current_speed > 1.1:
		_step_timer = 0.62
		_emit_footstep()


func _update_alertness(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or _player.is_dead_state():
		alertness = maxf(alertness - delta * 0.2, 0.0)
		return
	if perception.can_see and perception.time_since_seen < 0.35:
		var fov_bonus: float = 1.3 if alertness > 0.3 else 1.0
		var rate: float = (
			VisibilityEvaluator.detection_rate(
				perception.player_visibility, perception.distance_to_player, fov_bonus
			)
			* awareness_multiplier
		)
		alertness = clampf(alertness + rate * delta, 0.0, 1.0)
		_last_known = _player.global_position
		_lost_sight_timer = 0.0
	else:
		_lost_sight_timer += delta
		var decay: float = 0.035 if machine.is_searching() else 0.09
		alertness = maxf(alertness - decay * delta, 0.0)
	if alertness >= 0.995:
		if machine.state != NpcStateMachine.STATE_ALERT:
			_enter_state(NpcStateMachine.STATE_ALERT)
	elif alertness >= 0.36:
		if (
			machine.state == NpcStateMachine.STATE_PATROL
			or machine.state == NpcStateMachine.STATE_IDLE
		):
			_enter_state(NpcStateMachine.STATE_SUSPICIOUS)
		elif machine.state == NpcStateMachine.STATE_RETURN:
			_enter_state(NpcStateMachine.STATE_SUSPICIOUS)
	elif alertness < 0.12 and machine.state == NpcStateMachine.STATE_SUSPICIOUS:
		_enter_state(NpcStateMachine.STATE_RETURN)


func _update_state(delta: float) -> void:
	_state_timer += delta
	match machine.state:
		NpcStateMachine.STATE_IDLE:
			_state_idle(delta)
		NpcStateMachine.STATE_PATROL:
			_state_patrol(delta)
		NpcStateMachine.STATE_SUSPICIOUS:
			_state_suspicious(delta)
		NpcStateMachine.STATE_INVESTIGATE:
			_state_investigate(delta)
		NpcStateMachine.STATE_ALERT:
			_state_alert(delta)
		NpcStateMachine.STATE_SEARCH:
			_state_search(delta)
		NpcStateMachine.STATE_RETURN:
			_state_return(delta)
		NpcStateMachine.STATE_TALKING:
			_state_talking(delta)


func _state_idle(_delta: float) -> void:
	_has_move_target = false
	_idle_timer -= delta
	if _look_direction.length_squared() < 0.01 or _rng.randf() < 0.01:
		_look_direction = (
			Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)).normalized()
		)
	if _idle_timer <= 0.0 and patrol.has_points():
		patrol.advance()
		_move_target = patrol.current_point()
		_has_move_target = true
		_enter_state(NpcStateMachine.STATE_PATROL)
		_state_timer = 0.0
	elif _idle_timer <= 0.0:
		_idle_timer = _rng.randf_range(3.0, 6.0)


func _state_patrol(_delta: float) -> void:
	if not patrol.has_points():
		_enter_state(NpcStateMachine.STATE_IDLE)
		return
	_move_target = patrol.current_point()
	_has_move_target = true
	if _flat_distance_to(_move_target) < ARRIVE_DISTANCE:
		_has_move_target = false
		current_speed = 0.0
		_idle_timer = patrol.current_wait() + _rng.randf_range(0.4, 2.2)
		_enter_state(NpcStateMachine.STATE_IDLE)
		_state_timer = 0.0
		return
	if _rng.randf() < 0.004 and _bark_cooldown <= 0.0:
		_bark("radio")
	_look_direction = MathUtils.flat(_move_target - global_position).normalized()
	if _state_timer > 45.0:
		_enter_state(NpcStateMachine.STATE_IDLE)
		_state_timer = 0.0


func _state_suspicious(_delta: float) -> void:
	_has_move_target = false
	current_speed = 0.0
	if perception.can_see:
		_look_direction = MathUtils.flat(_player.global_position - global_position).normalized()
		if alertness > 0.55 and _bark_cooldown <= 0.0:
			_bark("suspicious")
		if alertness >= 0.995:
			_enter_state(NpcStateMachine.STATE_ALERT)
			return
	elif _last_known.length_squared() > 0.0:
		_look_direction = MathUtils.flat(_last_known - global_position).normalized()
	if _state_timer > 2.8:
		_state_timer = 0.0
		if perception.time_since_seen < 3.0:
			_enter_state(NpcStateMachine.STATE_INVESTIGATE)
			_move_target = _last_known
			_has_move_target = true
		else:
			_enter_state(NpcStateMachine.STATE_RETURN)


func _state_investigate(_delta: float) -> void:
	_has_move_target = true
	_move_target = _last_known
	if _flat_distance_to(_move_target) < 1.4:
		_has_move_target = false
		_look_direction = (
			Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)).normalized()
		)
	if perception.can_see and alertness > 0.7:
		_enter_state(NpcStateMachine.STATE_ALERT)
		return
	if _state_timer > 8.5:
		_state_timer = 0.0
		_enter_state(NpcStateMachine.STATE_SEARCH)
		_build_search_points(_last_known, 3)


func _state_alert(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or _player.is_dead_state():
		_enter_state(NpcStateMachine.STATE_SEARCH)
		_build_search_points(_last_known, 3)
		return
	_has_move_target = true
	if perception.can_see:
		_last_known = _player.global_position
	else:
		_move_target = _last_known
	if _flat_distance_to(_player.global_position) < ATTACK_RANGE and _attack_cooldown <= 0.0:
		_attack()
	_move_target = _player.global_position if perception.can_see else _last_known
	_look_direction = MathUtils.flat(_last_known - global_position).normalized()
	if _lost_sight_timer > 4.5:
		_state_timer = 0.0
		_build_search_points(_last_known, 4)
		_enter_state(NpcStateMachine.STATE_SEARCH)
		if _bark_cooldown <= 0.0:
			_bark("lost")


func _state_search(_delta: float) -> void:
	if _player != null and is_instance_valid(_player) and perception.can_see and alertness > 0.75:
		_enter_state(NpcStateMachine.STATE_ALERT)
		return
	if _search_points.is_empty():
		_build_search_points(_last_known, 3)
	if _search_index >= _search_points.size():
		_enter_state(NpcStateMachine.STATE_RETURN)
		_state_timer = 0.0
		return
	_move_target = _search_points[_search_index]
	_has_move_target = true
	_look_direction = MathUtils.flat(_move_target - global_position).normalized()
	if _flat_distance_to(_move_target) < 1.2:
		_has_move_target = false
		_search_index += 1
		current_speed = 0.0
		_check_hide_spot_nearby()
	if _state_timer > 18.0:
		_state_timer = 0.0
		_enter_state(NpcStateMachine.STATE_RETURN)


func _state_return(_delta: float) -> void:
	if not patrol.has_points():
		_enter_state(NpcStateMachine.STATE_IDLE)
		return
	var target: Vector3 = patrol.current_point()
	_move_target = target
	_has_move_target = true
	_look_direction = MathUtils.flat(target - global_position).normalized()
	if _flat_distance_to(target) < 1.2:
		_has_move_target = false
		current_speed = 0.0
		alertness = minf(alertness, 0.25)
		_enter_state(NpcStateMachine.STATE_PATROL)
		_state_timer = 0.0


func _state_talking(_delta: float) -> void:
	_has_move_target = false
	current_speed = 0.0
	if _player != null and is_instance_valid(_player):
		_look_direction = MathUtils.flat(_player.global_position - global_position).normalized()
	if not DialogueRunner.is_active():
		_enter_state(NpcStateMachine.STATE_IDLE)
		_state_timer = 0.0


func _update_movement(delta: float) -> void:
	if not _has_move_target:
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
		current_speed = MathUtils.flat(velocity).length()
		return
	var speed: float = patrol_speed
	if machine.state == NpcStateMachine.STATE_ALERT:
		speed = chase_speed
	elif (
		machine.state == NpcStateMachine.STATE_SEARCH
		or machine.state == NpcStateMachine.STATE_INVESTIGATE
	):
		speed = patrol_speed * 1.35
	agent.target_position = _move_target
	var next_point: Vector3 = agent.get_next_path_position()
	var direction: Vector3 = MathUtils.flat(next_point - global_position)
	if direction.length_squared() < 0.01:
		direction = MathUtils.flat(_move_target - global_position)
	if direction.length_squared() < 0.01:
		current_speed = 0.0
		return
	direction = direction.normalized()
	velocity.x = move_toward(velocity.x, direction.x * speed, 14.0 * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, 14.0 * delta)
	if direction.length_squared() > 0.01 and machine.state != NpcStateMachine.STATE_ALERT:
		rotation.y = lerp_angle(
			rotation.y, atan2(-direction.x, -direction.z), clampf(delta * 7.0, 0.0, 1.0)
		)
	current_speed = MathUtils.flat(velocity).length()


func _update_body(_delta: float) -> void:
	rig.set_locomotion(current_speed, chase_speed, false, is_on_floor())
	if _look_direction.length_squared() > 0.01:
		rig.set_look_direction(_look_direction, 0.85)
	if uses_flashlight:
		var want_light: bool = machine.is_searching() and not neutralized
		if rig.is_flashlight_enabled() != want_light:
			rig.set_flashlight_enabled(want_light)


func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta


func _attack() -> void:
	_attack_cooldown = 1.35
	rig.play_action("hit", 0.45)
	AudioDirector.play_3d("whoosh", global_position + Vector3(0.0, 1.2, 0.0), -4.0, 1.0)
	if _player != null and is_instance_valid(_player):
		_player.take_damage(attack_damage, global_position)
		EventBus.noise_emitted.emit(global_position, 0.5, npc_id)


func _bark(kind: String) -> void:
	_bark_cooldown = _rng.randf_range(4.0, 8.0)
	var bank: Array[String] = BARKS_SUSPICIOUS
	match kind:
		"alert":
			bank = BARKS_ALERT
		"lost":
			bank = BARKS_LOST
		"radio":
			bank = BARKS_PATROL
		"search":
			bank = BARKS_SEARCH
		_:
			bank = BARKS_SUSPICIOUS
	if bank.is_empty():
		return
	var line: String = bank[_rng.randi_range(0, bank.size() - 1)]
	EventBus.subtitle_requested.emit(display_name, line, 2.6)
	AudioDirector.play_3d(
		"radio_static",
		global_position + Vector3(0.0, 1.4, 0.0),
		-14.0,
		_rng.randf_range(0.9, 1.1),
		18.0
	)


func _enter_state(next_state: int, force: bool = false) -> void:
	if machine.state == next_state:
		return
	var previous: int = machine.state
	if not machine.transition(next_state, force):
		return
	_state_timer = 0.0
	EventBus.npc_state_changed.emit(npc_id, next_state)
	match next_state:
		NpcStateMachine.STATE_SUSPICIOUS:
			_has_move_target = false
			_bark("suspicious")
		NpcStateMachine.STATE_ALERT:
			_has_move_target = true
			_move_target = _last_known if _last_known.length_squared() > 0.0 else global_position
			StealthDirector.report_alert(self)
			_alert_neighbours()
			if _bark_cooldown <= 0.0:
				_bark("alert")
			AudioDirector.play_stinger("stinger_high")
		NpcStateMachine.STATE_SEARCH:
			if _bark_cooldown <= 0.0:
				_bark("search")
		NpcStateMachine.STATE_RETURN:
			if previous == NpcStateMachine.STATE_ALERT:
				alertness = minf(alertness, 0.3)
			patrol.resume_nearest(global_position)


func _alert_neighbours() -> void:
	for raw_npc: Node in get_tree().get_nodes_in_group("npc"):
		if raw_npc == self or not raw_npc.has_method("receive_alarm"):
			continue
		var other: Node3D = raw_npc as Node3D
		if other == null:
			continue
		if other.global_position.distance_to(global_position) < 22.0:
			raw_npc.call("receive_alarm", _last_known)


func receive_alarm(position: Vector3) -> void:
	if neutralized:
		return
	_last_known = position
	alertness = maxf(alertness, 0.72)
	_build_search_points(position, 3)
	_enter_state(NpcStateMachine.STATE_SEARCH, true)


func _on_noise_emitted(world_position: Vector3, loudness: float, source_id: String) -> void:
	if neutralized or source_id == npc_id or not is_inside_tree():
		return
	if loudness < 0.08:
		return
	if not perception.hear_noise(world_position, loudness):
		return
	var weight: float = clampf(loudness * 0.55, 0.08, 0.5)
	alertness = clampf(alertness + weight, 0.0, 0.95)
	_last_known = world_position
	if machine.state == NpcStateMachine.STATE_IDLE or machine.state == NpcStateMachine.STATE_PATROL:
		_enter_state(NpcStateMachine.STATE_INVESTIGATE)
		_move_target = world_position
		_has_move_target = true
		_state_timer = 0.0


func _on_alarm_changed(level: int) -> void:
	if level <= 0 or neutralized:
		return
	if machine.state == NpcStateMachine.STATE_PATROL or machine.state == NpcStateMachine.STATE_IDLE:
		_last_known = (
			_player.global_position
			if _player != null and is_instance_valid(_player)
			else global_position
		)
		_build_search_points(_last_known, 4)
		_enter_state(NpcStateMachine.STATE_SEARCH, true)


func _on_player_died() -> void:
	if neutralized:
		return
	_has_move_target = false
	velocity = Vector3.ZERO
	alertness = 0.0
	player_alert_off()


func player_alert_off() -> void:
	if (
		machine.state == NpcStateMachine.STATE_ALERT
		or machine.state == NpcStateMachine.STATE_SEARCH
	):
		_enter_state(NpcStateMachine.STATE_RETURN, true)


func _build_search_points(center: Vector3, count: int) -> void:
	_search_points.clear()
	_search_index = 0
	var offsets: Array[Vector3] = [
		Vector3(3.0, 0.0, 0.0),
		Vector3(-3.0, 0.0, 0.0),
		Vector3(0.0, 0.0, 3.0),
		Vector3(0.0, 0.0, -3.0),
		Vector3(4.5, 0.0, 4.5),
		Vector3(-4.5, 0.0, -4.5),
	]
	for index: int in mini(count, offsets.size()):
		_search_points.append(center + offsets[index])


func _check_hide_spot_nearby() -> void:
	for raw_spot: Node in get_tree().get_nodes_in_group("hide_spot"):
		var spot: HideSpot = raw_spot as HideSpot
		if spot == null or spot.occupant == null:
			continue
		if spot.global_position.distance_to(global_position) > 2.0:
			continue
		var occupant: Node3D = spot.occupant
		spot.release_occupant()
		alertness = 1.0
		_last_known = occupant.global_position
		_enter_state(NpcStateMachine.STATE_ALERT, true)
		_bark("alert")
		return


func notify_hide_spot_searched(spot: HideSpot) -> void:
	if spot == null or spot.occupant == null:
		return
	if machine.state != NpcStateMachine.STATE_SEARCH:
		return
	var occupant: Node3D = spot.occupant
	spot.release_occupant()
	alertness = 1.0
	_last_known = occupant.global_position
	_enter_state(NpcStateMachine.STATE_ALERT, true)
	_bark("alert")
	if occupant.has_method("add_panic"):
		occupant.call("add_panic", 35.0)


func _emit_footstep() -> void:
	AudioDirector.play_3d(
		"footstep_concrete",
		global_position + Vector3(0.0, 0.08, 0.0),
		-16.0,
		_rng.randf_range(0.92, 1.04),
		15.0
	)


func take_hit(amount: float, from_position: Vector3, takedown: bool) -> void:
	if neutralized:
		return
	if takedown:
		_neutralize(from_position, true)
		return
	health -= maxf(amount, 0.0)
	rig.play_action("hit", 0.5)
	AudioDirector.play_3d("impact_flesh", get_chest_position(), -4.0, 1.0)
	if health <= 0.0:
		_neutralize(from_position, false)
		return
	alertness = 1.0
	_last_known = from_position
	_lost_sight_timer = 0.0
	_enter_state(NpcStateMachine.STATE_ALERT, true)


func _neutralize(from_position: Vector3, takedown: bool) -> void:
	if neutralized:
		return
	neutralized = true
	health = 0.0
	machine.transition(NpcStateMachine.STATE_NEUTRALIZED, true)
	current_speed = 0.0
	velocity = Vector3.ZERO
	perception.set_process(false)
	perception.set_physics_process(false)
	if agent != null:
		agent.target_position = global_position
		agent.set_process(false)
	var fall_direction: Vector3 = global_position - from_position
	if fall_direction.length_squared() < 0.01:
		fall_direction = -global_transform.basis.z
	rig.set_downed(true, fall_direction)
	rig.set_flashlight_enabled(false)
	collision.disabled = true
	collision_layer = 0
	collision_mask = 0
	set_physics_process(false)
	EventBus.npc_neutralized.emit(npc_id)
	EventBus.npc_state_changed.emit(npc_id, NpcStateMachine.STATE_NEUTRALIZED)
	EventBus.story_event.emit("npc_down", {"npc": npc_id, "takedown": takedown})
	EventBus.toast_requested.emit("Security down" if not takedown else "Target subdued silently")


func get_alertness() -> float:
	return 0.0 if neutralized else alertness


func get_state_name() -> String:
	return machine.get_state_name()


func get_state_id() -> int:
	return machine.state


func is_neutralized() -> bool:
	return neutralized


func is_unaware() -> bool:
	return not neutralized and alertness < 0.55 and machine.state != NpcStateMachine.STATE_ALERT


func is_aware_of_player() -> bool:
	return not neutralized and (alertness >= 0.995 or machine.state == NpcStateMachine.STATE_ALERT)


func get_chest_position() -> Vector3:
	return global_position + Vector3(0.0, 1.25, 0.0)


func get_eye_position() -> Vector3:
	if rig != null:
		return rig.get_eye_position()
	return global_position + Vector3(0.0, 1.63, 0.0)


func get_eye_offset() -> float:
	return 1.63


func get_display_name() -> String:
	return display_name


func _flat_distance_to(target: Vector3) -> float:
	return MathUtils.flat(target - global_position).length()


func respawn() -> void:
	neutralized = false
	health = 2.0
	alertness = 0.0
	global_position = _spawn_position
	rotation.y = _spawn_yaw
	velocity = Vector3.ZERO
	rig.set_downed(false)
	collision.disabled = false
	collision_layer = 4
	collision_mask = 3
	set_physics_process(true)
	perception.set_process(true)
	perception.set_physics_process(true)
	agent.set_process(true)
	machine.reset()
	_enter_state(
		NpcStateMachine.STATE_PATROL if patrol.has_points() else NpcStateMachine.STATE_IDLE, true
	)
