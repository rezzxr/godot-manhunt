class_name NpcPerception
extends Node

## Vision and hearing for an NPC. Vision is a fov cone plus a physics ray to the
## player's chest; the player's own visibility score (light, posture, movement,
## flashlight) scales how fast the guard actually notices them. Sound is handled
## through the noise bus and does not need line of sight.

@export var view_distance: float = 21.0
@export var view_angle_degrees: float = 96.0
@export var eye_height: float = 1.63
@export var hearing_radius: float = 17.0

var observer: CharacterBody3D
var player: PlayerController
var can_see: bool = false
var distance_to_player: float = INF
var last_seen_position: Vector3 = Vector3.ZERO
var last_seen_time: float = -100.0
var time_since_seen: float = INF
var player_visibility: float = 0.0
var last_heard_position: Vector3 = Vector3.ZERO
var last_heard_time: float = -100.0

var _time: float = 0.0
var _ray_exclude: Array[RID] = []


func setup(observer_body: CharacterBody3D) -> void:
	observer = observer_body
	_ray_exclude.clear()
	if observer != null:
		_ray_exclude.append(observer.get_rid())
		eye_height = (
			observer.call("get_eye_offset") as float
			if observer.has_method("get_eye_offset")
			else 1.63
		)


func update_perception(delta: float) -> void:
	_time += delta
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as PlayerController
		if player == null:
			can_see = false
			return
	if observer == null or not is_instance_valid(observer):
		return
	var eye: Vector3 = get_eye_position()
	var target: Vector3 = player.get_chest_position()
	var offset: Vector3 = target - eye
	distance_to_player = offset.length()
	player_visibility = player.get_visibility_score()
	can_see = _evaluate_sight(eye, target, offset)
	if can_see:
		last_seen_position = player.global_position
		last_seen_time = _time
		time_since_seen = 0.0
	else:
		time_since_seen = _time - last_seen_time


func _evaluate_sight(eye: Vector3, target: Vector3, offset: Vector3) -> bool:
	if player.is_concealed():
		return false
	if distance_to_player > view_distance:
		return false
	if player_visibility <= 0.02:
		return false
	var forward: Vector3 = -observer.global_transform.basis.z
	var flat_offset: Vector3 = MathUtils.flat(offset)
	if flat_offset.length_squared() < 0.0001:
		return true
	var half_angle: float = deg_to_rad(view_angle_degrees * 0.5)
	var angle: float = forward.angle_to(flat_offset.normalized())
	var effective_distance: float = (
		view_distance * clampf(0.55 + player_visibility * 0.45, 0.55, 1.15)
	)
	if angle > half_angle and distance_to_player > effective_distance * 0.55:
		return false
	if distance_to_player > effective_distance:
		return false
	return _has_line_of_sight(eye, target)


func _has_line_of_sight(from_point: Vector3, to_point: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = observer.get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from_point, to_point
	)
	query.collision_mask = 1 | 2
	query.exclude = _ray_exclude
	query.hit_from_inside = false
	var result: Dictionary = space.intersect_ray(query)
	if result.is_empty():
		return true
	var collider: Object = result.get("collider")
	if collider == player:
		return true
	if collider is Node:
		var node: Node = collider as Node
		if player.is_ancestor_of(node):
			return true
	return false


func hear_noise(noise_position: Vector3, loudness: float) -> bool:
	if observer == null:
		return false
	var distance: float = observer.global_position.distance_to(noise_position)
	var radius: float = maxf(4.0, hearing_radius * clampf(loudness, 0.05, 1.0))
	if distance > radius:
		return false
	last_heard_position = noise_position
	last_heard_time = _time
	return true


func get_eye_position() -> Vector3:
	if observer == null:
		return Vector3.ZERO
	return observer.global_position + Vector3(0.0, eye_height, 0.0)


func get_forward() -> Vector3:
	if observer == null:
		return Vector3.FORWARD
	return -observer.global_transform.basis.z


func get_sight_confidence() -> float:
	if not can_see:
		return 0.0
	var distance_factor: float = clampf(
		1.0 - distance_to_player / maxf(view_distance, 1.0), 0.0, 1.0
	)
	return clampf(0.35 + distance_factor * 0.65, 0.0, 1.0)
